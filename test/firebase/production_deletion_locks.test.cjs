const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertFails,assertSucceeds}=req('@firebase/rules-unit-testing');
const {doc,setDoc,updateDoc,deleteDoc,getDoc}=req('firebase/firestore');
(async()=>{
const env=await initializeTestEnvironment({projectId:'demo-production-delete-locks',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('output/account-deletion-production-locks.rules','utf8')}});
const owner=env.authenticatedContext('owner',{email:'owner@example.test',email_verified:true}).firestore();
const member=env.authenticatedContext('member',{email:'member@example.test',email_verified:true}).firestore();
try{
 await env.withSecurityRulesDisabled(async c=>{
  const db=c.firestore();
  await setDoc(doc(db,'users/owner'),{});
  await setDoc(doc(db,'users/member'),{clientIds:{a:'c'}});
  for(const id of ['a','other'])await setDoc(doc(db,`accounts/${id}`),{ownerUid:'owner'});
  await setDoc(doc(db,'accounts/a/clients/c'),{uid:'member',email:'member@example.test',addedByUid:'owner'});
  await setDoc(doc(db,'accounts/a/lists/l'),{createdByUid:'member',participantEmails:[]});
  await setDoc(doc(db,'accounts/a/lists/l/receipts/r'),{createdByUid:'member',status:'uploading'});
  await setDoc(doc(db,'accounts/a/treasuries/t'),{ownerUid:'member',balance:100});
 });
 await assertSucceeds(updateDoc(doc(member,'accounts/a/treasuries/t'),{balance:90}));
 await assertSucceeds(getDoc(doc(member,'accounts/a/lists/l/receipts/r')));
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'_deletion_accounts/a'),{jobId:'job'}));
 await assertFails(updateDoc(doc(member,'accounts/a/treasuries/t'),{balance:80}));
 await assertFails(updateDoc(doc(owner,'accounts/a/treasuries/t'),{balance:80}));
 await assertFails(getDoc(doc(member,'accounts/a/lists/l/receipts/r')));
 await assertFails(getDoc(doc(owner,'accounts/a/lists/l/receipts/r')));
 await assertFails(deleteDoc(doc(owner,'accounts/a')));
 await assertFails(setDoc(doc(owner,'accounts/a'),{ownerUid:'owner'}));
 await assertFails(setDoc(doc(owner,'accounts/a/lists/new'),{createdByUid:'owner'}));
 await assertFails(deleteDoc(doc(owner,'_deletion_accounts/a')));
 await assertFails(setDoc(doc(owner,'_deletion_jobs/fake'),{status:'complete'}));
 await assertSucceeds(updateDoc(doc(owner,'accounts/other'),{name:'still writable'}));
 console.log('PASS 12 production lock and compatibility checks');
}finally{await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
