'use strict';
const {test, after} = require('node:test');
const assert = require('node:assert/strict');
const {initializeApp, deleteApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {getAuth} = require('firebase-admin/auth');
const {requestDeletion, runDeletion} = require('../deletion.cjs');
if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error('Tests require BOTH isolated emulators; production execution refused');
}
const app = initializeApp({projectId:'demo-deletion-safety'});
const db = getFirestore(app), auth = getAuth(app);
after(()=>deleteApp(app));
const recent = uid => ({uid,authTime:Math.floor(Date.now()/1000)});
function storage(paths=[]) {
  const objects = new Set(paths);
  return {objects, fail:false,
    async removePrefix(prefix) {if(this.fail) throw new Error('storage-offline');for(const p of objects) if(p.startsWith(prefix))objects.delete(p);},
    async removeObject(path) {objects.delete(path);},
    async removeActor(uid) {for(const p of objects)if(p.includes(`/receipts/${uid}/`))objects.delete(p);},
    async assertEmpty(prefix) {assert(![...objects].some(p=>p.startsWith(prefix)));},
  };
}

test('financial account: removes every participant record, images and stale links; preserves other account', async()=>{
  const id='delete-account',owner='account-owner';
  await db.doc(`accounts/${id}`).set({ownerUid:owner});
  await db.doc(`accounts/${id}/lists/list/receipts/photo`).set({createdByUid:'member'});
  await db.doc(`accounts/${id}/treasuries/t/transactions/nested`).set({amount:5});
  await db.doc('accounts/preserved').set({ownerUid:'member'});
  await db.doc('users/member').set({accountIds:[id,'preserved'],clientIds:{[id]:'c',preserved:'p'},activeAccountId:id});
  await db.doc('users/stale-map').set({accountIds:[],clientIds:{[id]:'c'}});
  await db.doc('client_links/member-link').set({accountIds:[id,'preserved']});
  await db.doc('account_invites/old').set({accountId:id});
  const photos=storage([`accounts/${id}/lists/list/receipts/member/photo`,'accounts/preserved/lists/x/receipts/member/keep']);
  const job=await requestDeletion(db,recent(owner),{kind:'account',accountId:id});
  await assert.rejects(requestDeletion(db,recent('attacker'),{kind:'account',accountId:id}),/permission-denied/);
  await runDeletion(db,auth,photos,job);
  assert.equal((await db.doc(`accounts/${id}`).get()).exists,false);
  assert.equal((await db.doc(`accounts/${id}/treasuries/t/transactions/nested`).get()).exists,false);
  assert.equal((await db.doc('account_invites/old').get()).exists,false);
  assert.deepEqual((await db.doc('users/member').get()).data(),{accountIds:['preserved'],clientIds:{preserved:'p'}});
  assert.deepEqual((await db.doc('users/stale-map').get()).data().clientIds,{});
  assert.equal((await db.doc('accounts/preserved').get()).exists,true);
  assert.equal(photos.objects.size,1);
  assert.equal((await db.doc(`_deletion_jobs/${job}`).get()).data().status,'verifying');
  // Simulate an old in-flight upload finishing after the initial purge.
  photos.objects.add(`accounts/${id}/lists/list/receipts/member/late`);
  await runDeletion(db,auth,photos,job,Date.now()+11*60*1000);
  assert.equal(photos.objects.size,1);
  assert.equal((await db.doc(`_deletion_jobs/${job}`).get()).data().status,'complete');
  await runDeletion(db,auth,photos,job,Date.now()+12*60*1000);
});

test('unauthorized, malformed and stale-login deletion requests never lock data',async()=>{
  await db.doc('accounts/secure').set({ownerUid:'real-owner'});
  await assert.rejects(requestDeletion(db,recent('intruder'),{kind:'account',accountId:'secure'}),/permission-denied/);
  await assert.rejects(requestDeletion(db,{uid:'real-owner',authTime:1},{kind:'account',accountId:'secure'}),/recent-login-required/);
  await assert.rejects(requestDeletion(db,recent('real-owner'),{kind:'account',accountId:'../secure'}),/invalid-account/);
  assert.equal((await db.doc('_deletion_accounts/secure').get()).exists,false);
});

test('user deletion retries storage failure; deletes owned jars and personal data but preserves participant identity',async()=>{
  const uid='departing-user',member='remaining-user',email='departing@example.test';
  await auth.createUser({uid,email});await auth.createUser({uid:member,email:'remaining@example.test'});
  await db.doc(`users/${uid}`).set({accountIds:['owned'],email});
  await db.doc(`users/${uid}/notes/private`).set({body:'private'});
  await db.doc(`users/${member}`).set({accountIds:['owned'],clientIds:{owned:'c'}});
  await db.doc('accounts/owned').set({ownerUid:uid});
  await db.doc('accounts/owned/expenses/by-member').set({createdByUid:member,total:80});
  await db.doc('shared_savings/owned-jar').set({ownerUid:uid});
  await db.doc('shared_savings/owned-jar/contributions/by-member').set({actorUid:member,amountMinor:500});
  await db.doc('accounts/another-owner').set({ownerUid:member});
  await db.doc('accounts/another-owner/expenses/preserve-value').set({createdByUid:uid,total:99});
  await db.doc('accounts/another-owner/clients/departing').set({uid,email,name:'Person'});
  await db.doc('accounts/another-owner/lists/shared').set({createdByUid:member,participantEmails:[email]});
  await db.doc('public_profiles/departing').set({uid,email});
  const photos=storage([`accounts/owned/lists/l/receipts/${member}/photo`,`users/${uid}/wallets/personal/receipts/${uid}/photo`,`accounts/another-owner/lists/l/receipts/${uid}/orphan`]);
  photos.fail=true;
  const job=await requestDeletion(db,recent(uid),{kind:'user'});
  await assert.rejects(runDeletion(db,auth,photos,job),/storage-offline/);
  assert.equal((await auth.getUser(uid)).disabled,true);
  assert.equal((await db.doc(`_deletion_jobs/${job}`).get()).data().status,'retry');
  photos.fail=false;
  await runDeletion(db,auth,photos,job);
  assert.equal((await db.doc('shared_savings/owned-jar/contributions/by-member').get()).exists,false);
  assert.equal((await db.doc(`users/${uid}/notes/private`).get()).exists,false);
  assert.equal((await db.doc('public_profiles/departing').get()).exists,false);
  assert.equal((await db.doc(`users/${member}`).get()).exists,true);
  assert.equal((await auth.getUser(member)).uid,member);
  const expense=(await db.doc('accounts/another-owner/expenses/preserve-value').get()).data();
  assert.equal(expense.total,99);assert.notEqual(expense.createdByUid,uid);
  assert.equal((await db.doc('accounts/another-owner/clients/departing').get()).data().email,'');
  assert.deepEqual((await db.doc('accounts/another-owner/lists/shared').get()).data().participantEmails,[]);
  assert.equal(photos.objects.size,0);
  await runDeletion(db,auth,photos,job,Date.now()+11*60*1000);
  await assert.rejects(auth.getUser(uid),e=>e.code==='auth/user-not-found');
  assert.equal((await auth.getUser(member)).uid,member);
  assert.equal((await db.doc(`_deletion_jobs/${job}`).get()).data().status,'complete');
});
