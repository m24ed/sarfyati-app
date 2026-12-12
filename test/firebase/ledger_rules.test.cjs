const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertFails,assertSucceeds}=req('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,updateDoc,deleteDoc,writeBatch,serverTimestamp}=req('firebase/firestore');
const {recordBalance}=require('./ledger_helpers.cjs');
(async()=>{
const env=await initializeTestEnvironment({projectId:'demo-ledger-safety',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
const owner=env.authenticatedContext('owner',{email:'owner@example.test',email_verified:true}).firestore();
const member=env.authenticatedContext('member',{email:'member@example.test',email_verified:true}).firestore();
const root='accounts/a/treasuries/t',wallet='users/owner/wallets/personal';
let passed=0;const yes=async x=>{await assertSucceeds(x);passed++;},no=async x=>{await assertFails(x);passed++;};
try {
 await env.withSecurityRulesDisabled(async c=>{
  await setDoc(doc(c.firestore(),'accounts/a'),{ownerUid:'owner'});
  await setDoc(doc(c.firestore(),'users/member'),{clientIds:{a:'c'}});
  await setDoc(doc(c.firestore(),'accounts/a/clients/c'),{uid:'member',email:'member@example.test',addedByUid:'owner'});
  await setDoc(doc(c.firestore(),root),{ownerUid:'member',balance:100});
  await setDoc(doc(c.firestore(),wallet),{balance:100,dataVersion:2});
 });
 await no(updateDoc(doc(owner,root),{balance:1000000}));
 await no(updateDoc(doc(member,root),{balance:1000000}));
 await no(updateDoc(doc(owner,wallet),{balance:1000000}));
 await no(setDoc(doc(owner,'accounts/a/treasuries/forged'),{ownerUid:'owner',balance:1000000}));
 await yes(setDoc(doc(owner,'accounts/a/treasuries/empty'),{ownerUid:'owner',balance:0}));
 let batch=writeBatch(member);const entry=recordBalance(batch,member,root,100,80,'member');await yes(batch.commit());
 await no(updateDoc(entry,{delta:999}));await no(deleteDoc(entry));
 await no(updateDoc(doc(member,root),{balance:100,lastBalanceEntryId:entry.id,balanceRevision:1}));
 batch=writeBatch(member);recordBalance(batch,member,root,80,70,'member',2,{delta:2});await no(batch.commit());
 batch=writeBatch(member);recordBalance(batch,member,root,80,70,'member',2,{actorUid:'owner'});await no(batch.commit());
 batch=writeBatch(member);recordBalance(batch,member,root,100,70,'member',2);await no(batch.commit());
 batch=writeBatch(member);recordBalance(batch,member,root,80,-10,'member',2);await no(batch.commit());
 batch=writeBatch(owner);recordBalance(batch,owner,wallet,100,125);await yes(batch.commit());
 await no(deleteDoc(doc(owner,wallet)));
 await no(deleteDoc(doc(owner,root)));
 await no(setDoc(doc(member,root+'/balance_entries/standalone'),{actorUid:'member',previousBalance:80,balance:70,delta:-10,revision:2,operation:'test',references:[],createdAt:serverTimestamp()}));
 if((await getDoc(doc(member,root))).data().balance!==80)throw Error('rejected writes changed money');
 console.log('PASSED',passed,'ledger integrity checks');
} finally {await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
