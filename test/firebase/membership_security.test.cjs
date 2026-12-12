const fs = require('node:fs');
const path = require('node:path');
const {createRequire}=require('node:module');
const req=createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertSucceeds,assertFails}=req('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,updateDoc}=req('firebase/firestore');
(async()=>{
 const env=await initializeTestEnvironment({projectId:'demo-membership-review',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
 let passed=0;const check=async(name,fn)=>{await fn();console.log('PASS',name);passed++;};
 const db=(uid,verified=true)=>env.authenticatedContext(uid,{email:uid+'@example.com',email_verified:verified}).firestore();
 try{
 await env.withSecurityRulesDisabled(async c=>{
  const d=c.firestore();
  for(const uid of ['owner','alice','bob','attacker']) await setDoc(doc(d,'users/'+uid),{accountIds:uid==='attacker'?[]:['a'],clientIds:uid==='alice'?{a:'ca'}:uid==='bob'?{a:'cb'}:{}});
  await setDoc(doc(d,'accounts/a'),{ownerUid:'owner',name:'a'});
  for(const uid of ['alice','bob']) await setDoc(doc(d,'accounts/a/clients/c'+uid[0]),{email:uid+'@example.com',addedByUid:'owner',uid});
  await setDoc(doc(d,'accounts/a/lists/l'),{createdByUid:'owner',participantEmails:['alice@example.com','bob@example.com']});
  await setDoc(doc(d,'accounts/a/advances/bob'),{clientId:'cb',clientUid:'bob',createdByUid:'owner'});
 });
 await check('owner retains account access',()=>assertSucceeds(getDoc(doc(db('owner'),'accounts/a'))));
 await check('existing owner-invited client retains access',()=>assertSucceeds(getDoc(doc(db('alice'),'accounts/a'))));
 await check('participant reads shared list',()=>assertSucceeds(getDoc(doc(db('alice'),'accounts/a/lists/l'))));
 await check('forged accountIds give no access',async()=>{await updateDoc(doc(db('attacker'),'users/attacker'),{accountIds:['a']});await assertFails(getDoc(doc(db('attacker'),'accounts/a')));});
 await check('forged clientIds give no access',async()=>{await updateDoc(doc(db('attacker'),'users/attacker'),{clientIds:{a:'ca'}});await assertFails(getDoc(doc(db('attacker'),'accounts/a')));});
 await check('cannot claim someone elses advance',async()=>{await updateDoc(doc(db('alice'),'users/alice'),{clientIds:{a:'cb'}});await assertFails(getDoc(doc(db('alice'),'accounts/a/advances/bob')));await updateDoc(doc(db('alice'),'users/alice'),{clientIds:{a:'ca'}});});
 await check('unverified email cannot use invitation',()=>assertFails(getDoc(doc(db('alice',false),'accounts/a'))));
 await check('participant cannot mint owner-approved client',()=>assertFails(setDoc(doc(db('alice'),'accounts/a/clients/fake'),{email:'attacker@example.com',addedByUid:'owner'})));
 await check('revoked email loses access',async()=>{await updateDoc(doc(db('owner'),'accounts/a/clients/ca'),{email:'revoked@example.com'});await assertFails(getDoc(doc(db('alice'),'accounts/a')));});
 console.log('PASSED',passed);
 }finally{await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1});
