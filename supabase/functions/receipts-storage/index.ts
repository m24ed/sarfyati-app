import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const firebaseProjectId = "sarfiyat-app";
const bucketName = "receipts";
const maxBytes = 10 * 1024 * 1024;
const issuer = `https://securetoken.google.com/${firebaseProjectId}`;
const jwksUrl = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

type Claims = {
  aud?: string | string[];
  exp?: number;
  iat?: number;
  iss?: string;
  sub?: string;
};

let jwksCache: { expiresAt: number; keys: JsonWebKey[] } | null = null;

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8" },
  });
}

function decodeBase64Url(value: string): Uint8Array {
  const normalized = value.replace(/-/g, "+").replace(/_/g, "/");
  const padded = normalized + "=".repeat((4 - normalized.length % 4) % 4);
  const binary = atob(padded);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function decodeJsonPart(value: string): Record<string, unknown> {
  try {
    return JSON.parse(new TextDecoder().decode(decodeBase64Url(value)));
  } catch {
    throw new Error("invalid_token");
  }
}

async function googleKeys(): Promise<JsonWebKey[]> {
  const now = Date.now();
  if (jwksCache && jwksCache.expiresAt > now) return jwksCache.keys;
  const response = await fetch(jwksUrl);
  if (!response.ok) throw new Error("firebase_keys_unavailable");
  const payload = await response.json() as { keys?: JsonWebKey[] };
  if (!Array.isArray(payload.keys)) throw new Error("firebase_keys_invalid");
  jwksCache = { keys: payload.keys, expiresAt: now + 30 * 60 * 1000 };
  return payload.keys;
}

async function verifyFirebaseToken(token: string): Promise<Claims> {
  const parts = token.split(".");
  if (parts.length !== 3) throw new Error("invalid_token");
  const header = decodeJsonPart(parts[0]);
  const claims = decodeJsonPart(parts[1]) as Claims;
  if (header.alg !== "RS256" || typeof header.kid !== "string") {
    throw new Error("invalid_token");
  }
  const key = (await googleKeys()).find((candidate) => candidate.kid === header.kid);
  if (!key) {
    jwksCache = null;
    throw new Error("invalid_token");
  }
  const cryptoKey = await crypto.subtle.importKey(
    "jwk",
    key,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const signed = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  const valid = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    decodeBase64Url(parts[2]),
    signed,
  );
  const now = Math.floor(Date.now() / 1000);
  const audienceMatches = claims.aud === firebaseProjectId ||
    (Array.isArray(claims.aud) && claims.aud.includes(firebaseProjectId));
  if (
    !valid ||
    claims.iss !== issuer ||
    !audienceMatches ||
    typeof claims.sub !== "string" ||
    claims.sub.length === 0 ||
    claims.sub.length > 128 ||
    typeof claims.exp !== "number" ||
    claims.exp <= now ||
    typeof claims.iat !== "number" ||
    claims.iat > now + 60
  ) {
    throw new Error("invalid_token");
  }
  return claims;
}

function safeSegment(value: string): boolean {
  return /^[A-Za-z0-9:_-]{1,160}$/.test(value);
}

function receiptDocument(path: string, uid: string): {
  documentPath: string;
  uploaderId: string;
} | null {
  const parts = path.split("/");
  if (parts.some((part) => !safeSegment(part))) return null;

  if (
    parts.length === 7 &&
    parts[0] === "accounts" &&
    parts[2] === "lists" &&
    parts[4] === "receipts"
  ) {
    return {
      documentPath: `accounts/${parts[1]}/lists/${parts[3]}/receipts/${parts[6]}`,
      uploaderId: parts[5],
    };
  }

  if (
    parts.length === 9 &&
    parts[0] === "accounts" &&
    parts[2] === "lists" &&
    parts[4] === "sublists" &&
    parts[6] === "receipts"
  ) {
    return {
      documentPath:
        `accounts/${parts[1]}/lists/${parts[3]}/sublists/${parts[5]}/receipts/${parts[8]}`,
      uploaderId: parts[7],
    };
  }

  if (
    parts.length === 7 &&
    parts[0] === "users" &&
    parts[1] === uid &&
    parts[2] === "wallets" &&
    parts[3] === "personal" &&
    parts[4] === "receipts"
  ) {
    return {
      documentPath: `users/${parts[1]}/wallets/personal/receipts/${parts[6]}`,
      uploaderId: parts[5],
    };
  }

  if (
    parts.length === 9 &&
    parts[0] === "users" &&
    parts[1] === uid &&
    parts[2] === "wallets" &&
    parts[3] === "personal" &&
    parts[4] === "lists" &&
    parts[6] === "receipts"
  ) {
    return {
      documentPath: `users/${parts[1]}/wallets/personal/lists/${parts[5]}/receipts/${parts[8]}`,
      uploaderId: parts[7],
    };
  }

  return null;
}

async function authorizedReceipt(
  token: string,
  documentPath: string,
): Promise<Record<string, unknown>> {
  const encodedPath = documentPath.split("/").map(encodeURIComponent).join("/");
  const url =
    `https://firestore.googleapis.com/v1/projects/${firebaseProjectId}/databases/(default)/documents/${encodedPath}`;
  const response = await fetch(url, {
    headers: { authorization: `Bearer ${token}` },
  });
  if (response.status === 403 || response.status === 404) {
    throw new Error("receipt_access_denied");
  }
  if (!response.ok) throw new Error("firestore_unavailable");
  return await response.json() as Record<string, unknown>;
}

const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
const secretKey = secretKeys.default ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const storage = createClient(supabaseUrl, secretKey, {
  auth: { persistSession: false, autoRefreshToken: false },
}).storage.from(bucketName);

async function boundedImage(request: Request): Promise<Uint8Array> {
  const length = Number(request.headers.get("content-length") ?? 0);
  if (length > maxBytes) throw new Error("invalid_image_size");
  const reader = request.body?.getReader();
  if (!reader) throw new Error("invalid_image_size");
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    while (true) {
      const {done, value} = await reader.read();
      if (done) break;
      size += value.length;
      if (size > maxBytes) {
        await reader.cancel();
        throw new Error("invalid_image_size");
      }
      chunks.push(value);
    }
  } finally { reader.releaseLock(); }
  if (size === 0) throw new Error("invalid_image_size");
  const result = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) { result.set(chunk, offset); offset += chunk.length; }
  return result;
}

async function missingStorageObject(error: unknown): Promise<boolean> {
  const failure = error as { message?: string; statusCode?: string; originalError?: unknown };
  if (failure.statusCode === "404" || failure.message?.toLowerCase().includes("not found")) return true;
  // download() in the pinned SDK wraps an unsuccessful binary response as
  // StorageUnknownError. Inspect its response instead of the "{}" message.
  if (failure.originalError instanceof Response) {
    const response = failure.originalError;
    if (response.status === 404) return true;
    try {
      const body = await response.clone().json();
      return body.code === "NoSuchKey" || String(body.statusCode) === "404";
    } catch { return false; }
  }
  return false;
}

Deno.serve(async (request: Request) => {
  try {
    if (!["GET", "POST", "DELETE"].includes(request.method)) {
      return json(405, { error: "method_not_allowed" });
    }
    const authorization = request.headers.get("authorization") ?? "";
    if (!authorization.startsWith("Bearer ")) return json(401, { error: "unauthorized" });
    const token = authorization.slice(7);
    const claims = await verifyFirebaseToken(token);
    const uid = claims.sub!;

    const path = request.headers.get("x-receipt-path") ?? "";
    const target = receiptDocument(path, uid);
    if (!target) return json(400, { error: "invalid_receipt_path" });

    const firestoreDocument = await authorizedReceipt(token, target.documentPath);
    const fields = (firestoreDocument.fields ?? {}) as Record<string, any>;
    // A readable metadata ID must not authorize a different uploader's file.
    if (fields.createdByUid?.stringValue !== target.uploaderId) {
      return json(403, { error: "receipt_access_denied" });
    }

    if (request.method === "POST") {
      if (target.uploaderId !== uid) return json(403, { error: "upload_not_allowed" });
      if (
        fields.createdByUid?.stringValue !== uid ||
        fields.status?.stringValue !== "uploading"
      ) {
        return json(403, { error: "upload_not_allowed" });
      }
      const contentType = (request.headers.get("content-type") ?? "").split(";")[0];
      if (contentType !== "image/jpeg" && contentType !== "image/png") {
        return json(415, { error: "unsupported_image_type" });
      }
      const bytes = await boundedImage(request);
      if (fields.contentType?.stringValue !== contentType ||
          Number(fields.size?.integerValue) !== bytes.length) {
        return json(400, { error: "image_metadata_mismatch" });
      }
      const signature = contentType === "image/png"
        ? [137, 80, 78, 71, 13, 10, 26, 10] : [255, 216, 255];
      if (!signature.every((value, i) => bytes[i] === value)) {
        return json(415, { error: "unsupported_image_type" });
      }
      const { error } = await storage.upload(path, bytes, {
        contentType,
        cacheControl: "3600",
        upsert: true,
      });
      if (error) throw new Error(`storage_upload_failed:${error.message}`);
      // Deletion can lock the account while the upload is in flight. Do not
      // leave a newly uploaded object after its metadata/access disappeared.
      try {
        const current = await authorizedReceipt(token, target.documentPath);
        const currentFields = (current.fields ?? {}) as Record<string, any>;
        if (currentFields.createdByUid?.stringValue !== uid) {
          throw new Error("receipt_access_denied");
        }
      } catch (accessError) {
        const cleanup = await storage.remove([path]);
        if (cleanup.error) throw new Error("storage_cleanup_failed");
        throw accessError;
      }
      return json(200, { ok: true });
    }

    if (request.method === "GET") {
      const { data, error } = await storage.download(path);
      if (error) {
        if (await missingStorageObject(error)) {
          return json(404, { error: "receipt_not_found" });
        }
        throw new Error(`storage_download_failed:${error.message}`);
      }
      return new Response(await data.arrayBuffer(), {
        status: 200,
        headers: {
          "content-type": data.type || "application/octet-stream",
          "cache-control": "private, no-store",
          "x-content-type-options": "nosniff",
        },
      });
    }

    if (request.method === "DELETE") {
      if (uid !== target.uploaderId) {
        const parts = target.documentPath.split("/");
        if (parts[0] !== "accounts") return json(403, { error: "delete_not_allowed" });
        const account = await authorizedReceipt(token, `accounts/${parts[1]}`);
        const accountFields = (account.fields ?? {}) as Record<string, any>;
        if (accountFields.ownerUid?.stringValue !== uid) {
          return json(403, { error: "delete_not_allowed" });
        }
      }
      const { error } = await storage.remove([path]);
      if (error && !error.message.toLowerCase().includes("not found")) {
        throw new Error(`storage_delete_failed:${error.message}`);
      }
      return json(200, { ok: true });
    }

    return json(405, { error: "method_not_allowed" });
  } catch (error) {
    const message = error instanceof Error ? error.message : "unknown_error";
    if (message === "invalid_image_size") return json(413, { error: message });
    if (message === "invalid_token") return json(401, { error: "unauthorized" });
    if (message === "receipt_access_denied") return json(403, { error: "receipt_access_denied" });
    if (message === "firestore_unavailable" || message === "firebase_keys_unavailable") {
      return json(503, { error: "authorization_service_unavailable" });
    }
    console.error(message);
    return json(500, { error: "receipt_storage_failed" });
  }
});

