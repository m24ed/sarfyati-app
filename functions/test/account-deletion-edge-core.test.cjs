const {test, after} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {webcrypto, randomUUID} = require('node:crypto');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getFirestore, FieldValue, FieldPath} = require('firebase-admin/firestore');
const {getAuth} = require('firebase-admin/auth');
if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error('Both isolated emulators required; production refused');
}
const app = initializeApp({projectId:'demo-deletion-safety'}, 'edge-core-tests');
const db = getFirestore(app), auth = getAuth(app);
after(async()=>{await db.terminate();await deleteApp(app);});
const source = readFileSync('supabase/functions/account-deletion/deletion.js','utf8')
  .replace(/^import .*;$/m,'').replace('export {requestDeletion, runDeletion, removeAccountLinks};','return {requestDeletion,runDeletion};');
// Keep Promise in the same realm as Firestore's transaction callback check.
const {requestDeletion, runDeletion} = new Function('FieldValue','FieldPath','crypto',source)(FieldValue,FieldPath,{randomUUID});

test('hosted owner deletion needs no second login prompt, rejects other users, recursively cleans and resumes',async()=>{
  const id='edge-only-account',owner='edge-owner';
  await db.doc(`accounts/${id}`).set({ownerUid:owner});
  await db.doc(`accounts/${id}/treasuries/absent-root/balance_entries/orphan`).set({amount:10});
  await db.doc(`accounts/${id}/lists/l/sublists/s/receipts/participant`).set({createdByUid:'participant'});
  await db.doc('accounts/edge-preserved').set({ownerUid:owner});
  await db.doc('users/edge-participant').set({accountIds:[id,'edge-preserved'],clientIds:{[id]:'client'}});
  await assert.rejects(requestDeletion(db,{uid:'intruder',authTime:1},{kind:'account',accountId:id}),/permission-denied/);
  assert.equal((await db.doc(`_deletion_accounts/${id}`).get()).exists,false);
  const job=await requestDeletion(db,{uid:owner,authTime:1},{kind:'account',accountId:id});
  assert.equal(await requestDeletion(db,{uid:owner,authTime:1},{kind:'account',accountId:id}),job);
  const paths=new Set([`accounts/${id}/lists/l/receipts/participant/photo`,'accounts/edge-preserved/lists/l/receipts/participant/photo']);
  const storage={async removePrefix(prefix){for(const p of paths)if(p.startsWith(prefix))paths.delete(p);},async assertEmpty(prefix){assert(![...paths].some(p=>p.startsWith(prefix)));}};
  await runDeletion(db,auth,storage,job);
  assert.equal((await db.doc(`accounts/${id}/treasuries/absent-root/balance_entries/orphan`).get()).exists,false);
  assert.equal((await db.doc(`accounts/${id}/lists/l/sublists/s/receipts/participant`).get()).exists,false);
  assert.equal((await db.doc(`accounts/${id}`).get()).exists,false);
  assert.equal((await db.doc('accounts/edge-preserved').get()).exists,true);
  assert.equal((await db.doc('users/edge-participant').get()).data().accountIds.join(','),'edge-preserved');
  assert.equal(paths.size,1);
  assert.equal((await db.doc(`_deletion_jobs/${job}`).get()).data().status,'verifying');
  paths.add(`accounts/${id}/late-upload`);
  await runDeletion(db,auth,storage,job,Date.now()+660000);
  assert.equal(paths.size,1);
  assert.equal((await db.doc(`_deletion_jobs/${job}`).get()).data().status,'complete');
});

test('user-identity deletion still requires recent login',async()=>{
  await assert.rejects(requestDeletion(db,{uid:'edge-owner',authTime:1},{kind:'user'}),/recent-login-required/);
});
