const {recordBalance}=require('./ledger_helpers.cjs');
const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertFails,assertSucceeds}=req('@firebase/rules-unit-testing');
const {doc,setDoc,updateDoc,deleteDoc,getDoc,serverTimestamp,writeBatch}=req('firebase/firestore');
(async()=>{
const env=await initializeTestEnvironment({projectId:'demo-deletion-lock',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
const owner=env.authenticatedContext('owner',{email:'owner@example.test',email_verified:true}).firestore();
const member=env.authenticatedContext('member',{email:'member@example.test',email_verified:true}).firestore();
try {
 await env.withSecurityRulesDisabled(async c=>{
  const db=c.firestore();
  await setDoc(doc(db,'users/owner'),{});
  await setDoc(doc(db,'users/member'),{clientIds:{a:'c'},accountIds:['a']});
  await setDoc(doc(db,'accounts/a'),{ownerUid:'owner'});
  await setDoc(doc(db,'accounts/a/clients/c'),{uid:'member',email:'member@example.test',addedByUid:'owner'});
  await setDoc(doc(db,'accounts/a/lists/l'),{createdByUid:'member',participantEmails:[]});
  await setDoc(doc(db,'accounts/a/treasuries/t'),{ownerUid:'member',balance:100});
  await setDoc(doc(db,'shared_savings/j'),{ownerUid:'owner',ownerName:'Owner',memberEmails:['member@example.test'],archived:false});
 });
 const initial=writeBatch(member);recordBalance(initial,member,'accounts/a/treasuries/t',100,90,'member');await assertSucceeds(initial.commit());
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'_deletion_accounts/a'),{jobId:'job'}));
 await assertFails(updateDoc(doc(member,'accounts/a/treasuries/t'),{balance:80}));
 await assertFails(updateDoc(doc(owner,'accounts/a/treasuries/t'),{balance:80}));
 await assertFails(setDoc(doc(owner,'accounts/a/lists/new'),{createdByUid:'owner'}));
 await assertFails(deleteDoc(doc(owner,'_deletion_accounts/a')));
 await assertFails(setDoc(doc(owner,'_deletion_jobs/fake'),{status:'complete'}));
 await assertFails(setDoc(doc(owner,'accounts/a'),{ownerUid:'owner'}));
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'_deletion_users/owner'),{jobId:'job'}));
 await assertFails(setDoc(doc(owner,'accounts/new'),{ownerUid:'owner'}));
 await assertFails(setDoc(doc(owner,'users/owner/wallets/personal'),{balance:100}));
 await assertFails(setDoc(doc(member,'shared_savings/j/contributions/new'),{actorUid:'member',actorName:'Member',participantKey:'email:member@example.test',participantName:'member@example.test',amountMinor:500,date:serverTimestamp(),note:'',createdAt:serverTimestamp()}));
 await assertSucceeds(setDoc(doc(member,'users/member/wallets/personal'),{balance:0}));
 console.log('PASS 11 deletion lock and isolation checks');
} finally {await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
