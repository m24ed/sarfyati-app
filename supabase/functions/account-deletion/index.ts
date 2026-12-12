import {initializeApp, cert} from "npm:firebase-admin@13.5.0/app";
import {getAuth} from "npm:firebase-admin@13.5.0/auth";
import {Firestore} from "npm:firebase-admin@13.5.0/firestore";
import {Storage} from "npm:@google-cloud/storage@7.22.0";
import {createClient} from "npm:@supabase/supabase-js@2.57.4";
import {requestDeletion, runDeletion} from "./deletion.js";
import {receiptStorage} from "./receipt-storage.js";
import {legacyStorage, combineStorage} from "./legacy-storage.js";

const projectId = "sarfiyat-app";
const json = (status: number, data: unknown) => Response.json(data, {status});
// Deployment remains disabled until credentials AND production lock rules
// have been verified. No secrets belong in these files or the mobile app.
let runtime: any;
function services() {
  if (runtime) return runtime;
  const account = JSON.parse(Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") || "{}");
  if (account.project_id !== projectId || !account.private_key || !account.client_email) throw new Error("not-configured");
  const secret = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") || "{}").default || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secret) throw new Error("not-configured");
  const app = initializeApp({projectId, credential: cert(account)});
  const db = new Firestore({projectId, preferRest: true, credentials: {client_email: account.client_email, private_key: account.private_key}});
  const url = Deno.env.get("SUPABASE_URL")!;
  const receipts = combineStorage(receiptStorage(url, secret), legacyStorage(new Storage({projectId, credentials: account}).bucket("sarfiyat-app.firebasestorage.app")));
  runtime = {db, auth: getAuth(app), receipts, sb: createClient(url, secret, {auth: {persistSession: false}})};
  return runtime;
}

async function work(s: any, jobId: string) {
  const snap = await s.db.doc(`_deletion_jobs/${jobId}`).get();
  const job = snap.data();
  if (!job || job.kind !== "account" || job.executionEnvironment !== "supabase") return;
  await runDeletion(s.db, s.auth, s.receipts, jobId);
}

Deno.serve(async request => {
  if (request.method !== "POST") return json(405, {error: "method_not_allowed"});
  try {
    const s = services();
    const body = await request.json();
    const bearer = request.headers.get("authorization") || "";
    if (!bearer.startsWith("Bearer ")) return json(401, {error: "unauthorized"});
    const token = bearer.slice(7);
    const {data: settings, error: settingsError} = await s.sb.from("account_deletion_settings").select("enabled,test_only,test_account_ids").eq("id", true).single();
    if (settingsError) return json(503, {error: "not_configured"});
    if (body.action === "health") {
      await s.auth.verifyIdToken(token, true);
      await s.db.listCollections();
      return json(200, {credentials: "connected", enabled: settings.enabled === true});
    }
    if (settings.enabled !== true) return json(503, {error: "not_configured"});
    if (body.action === "tick") {
      const {data, error} = await s.sb.rpc("verify_account_deletion_worker", {candidate: token});
      if (error || data !== true) return json(401, {error: "unauthorized"});
      const jobs = await s.db.collection("_deletion_jobs")
        .where("executionEnvironment", "==", "supabase")
        .where("status", "in", ["pending", "running", "retry", "verifying"]).limit(20).get();
      // Do not re-run the expensive verification pass until ten minutes have
      // elapsed. Leases make app retries and scheduled retries safe together.
      for (const doc of jobs.docs) {
        const j = doc.data();
        if (j.kind !== "account" || (j.leaseUntil || 0) > Date.now()) continue;
        if (j.status === "verifying" && Date.now() - j.cleanedAt < 600000) continue;
        // One job per tick avoids exceeding the worker lifetime for queues.
        EdgeRuntime.waitUntil(work(s, doc.id).catch(() => {})); break;
      }
      return json(200, {ok: true});
    }
    if (!["delete", "status"].includes(body.action) || typeof body.accountId !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(body.accountId)) return json(400, {error: "invalid_request"});
    if (settings.test_only === true && !settings.test_account_ids.includes(body.accountId)) return json(403, {error: "forbidden"});
    // Verify the Firebase identity server-side, including revoked/disabled users.
    const identity = await s.auth.verifyIdToken(token, true);
    const jobId = `account_${body.accountId}`;
    const jobRef = s.db.doc(`_deletion_jobs/${jobId}`);
    if (body.action === "delete") {
      await requestDeletion(s.db, {uid: identity.uid, authTime: identity.auth_time}, {kind: "account", accountId: body.accountId});
      const job = (await jobRef.get()).data();
      if (job.uid !== identity.uid || job.kind !== "account") return json(403, {error: "forbidden"});
      await jobRef.update({executionEnvironment: "supabase"});
      // Durable job + cron allows deletion to continue after the app closes.
      EdgeRuntime.waitUntil(work(s, jobId).catch(() => {}));
    }
    const job = (await jobRef.get()).data();
    if (!job || job.uid !== identity.uid || job.kind !== "account") return json(403, {error: "forbidden"});
    return json(200, {status: job.status});
  } catch (error) {
    const code = (error as any)?.code || (error as Error)?.message;
    if (code === "permission-denied" || code === "account-owner-changed") return json(403, {error: "forbidden"});
    if (String(code).startsWith("auth/")) return json(401, {error: "unauthorized"});
    if (code === "not-configured") return json(503, {error: "not_configured"});
    return json(503, {error: "unavailable"});
  }
});
