'use strict';
// Disposable fixtures only. Reuses the existing administrator login in memory.
const path = require('node:path');
const crypto = require('node:crypto');
const fs = require('node:fs');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {Firestore} = require('firebase-admin/firestore');

async function main() {
  const cli = path.resolve(__dirname, '../tmp/receipt-rule-tools/node_modules/firebase-tools/lib');
  const login = require(path.join(cli, 'auth'));
  const api = require(path.join(cli, 'api'));
  const account = login.getProjectDefaultAccount(path.resolve(__dirname, '..'));
  if (!account?.tokens?.refresh_token) throw new Error('admin-login-required');
  const app = initializeApp({projectId: 'sarfiyat-app', credential: {getAccessToken: async () => {
    const token = await login.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform', 'https://www.googleapis.com/auth/firebase']);
    return {access_token: token.access_token, expires_in: token.expires_in || 3600};
  }}}, 'receipt-live-check');
  const db = new Firestore({projectId: 'sarfiyat-app', preferRest: true, credentials: {
    type: 'authorized_user', client_id: api.clientId(), client_secret: api.clientSecret(), refresh_token: account.tokens.refresh_token,
  }});
  const auth = getAuth(app);
  const suffix = crypto.randomUUID().replaceAll('-', '');
  const uid = `receipt_test_${suffix}`;
  const email = `${uid}@example.invalid`;
  const password = crypto.randomBytes(32).toString('base64url');
  const doc = db.doc(`users/${uid}/wallets/personal/receipts/live_check`);
  const objectPath = `users/${uid}/wallets/personal/receipts/${uid}/live_check`;
  const bytes = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=', 'base64');
  const metadata = {createdByUid: uid, status: 'uploading', contentType: 'image/png', size: bytes.length};
  const endpoint = 'https://ovlxszhpbtzfxbocogya.supabase.co/functions/v1/receipts-storage';
  let created = false, token;
  const call = (method, body) => fetch(endpoint, {method, headers: {authorization: `Bearer ${token}`, 'x-receipt-path': objectPath, 'content-type': 'image/png'}, ...(body ? {body, duplex: 'half'} : {})});
  const check = async (response, expected, label) => {
    if (response.status !== expected) throw new Error(`${label}-status-${response.status}`);
    console.log(`PASS ${label}`);
  };
  try {
    await auth.createUser({uid, email, password}); created = true;
    const source = fs.readFileSync(path.resolve(__dirname, '../lib/firebase_options.dart'), 'utf8');
    const apiKey = source.match(/apiKey: '([^']+)'/)[1];
    const signin = await fetch(`https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${apiKey}`, {method: 'POST', headers: {'content-type': 'application/json'}, body: JSON.stringify({email, password, returnSecureToken: true})});
    const result = await signin.json();
    if (!signin.ok || !result.idToken) throw new Error(`test-signin-failed-${result.error?.message || signin.status}`);
    token = result.idToken;
    await doc.set(metadata);
    await check(await call('POST', bytes), 200, 'live-upload');
    const read = await call('GET'); await check(read, 200, 'live-read');
    if (!Buffer.from(await read.arrayBuffer()).equals(bytes)) throw new Error('image-byte-mismatch');
    await check(await call('DELETE'), 200, 'live-delete');
    await check(await call('GET'), 404, 'deleted-image-absent');
    // Start authorization with metadata present, pause the body, then remove
    // access before storage upload completes. No real account is involved.
    const stream = new ReadableStream({async start(controller) {
      controller.enqueue(bytes.subarray(0, 8));
      await new Promise(resolve => setTimeout(resolve, 4000));
      await doc.delete();
      controller.enqueue(bytes.subarray(8)); controller.close();
    }});
    await check(await call('POST', stream), 403, 'access-removed-during-upload');
    await doc.set(metadata);
    await check(await call('GET'), 404, 'race-image-absent');
  } finally {
    // Remove test object while its fixture metadata still permits deletion.
    if (token) {await doc.set(metadata); await check(await call('DELETE'), 200, 'fixture-storage-cleanup');}
    await doc.delete();
    if (created) await auth.deleteUser(uid);
    await db.terminate(); await deleteApp(app);
    console.log('Disposable fixture cleanup finished');
  }
}
main().catch(error => {console.error(String(error.message).replace(/[^a-zA-Z0-9_-]/g, '_')); process.exitCode = 1;});
