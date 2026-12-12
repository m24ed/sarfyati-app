const {recordBalance}=require('./ledger_helpers.cjs');
const fs=require('fs'),path=require('path');
const req=require('module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertFails}=req('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,updateDoc,runTransaction,writeBatch,increment,disableNetwork,enableNetwork}=req('firebase/firestore');
(async()=>{
const env=await initializeTestEnvironment({projectId:'demo-financial-safety',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
const client=()=>env.authenticatedContext('owner',{email:'owner@example.test',email_verified:true}).firestore();
const a=client(),b=client();
const seed=()=>env.withSecurityRulesDisabled(async c=>{await setDoc(doc(c.firestore(),'accounts/a'),{ownerUid:'owner'});await setDoc(doc(c.firestore(),'accounts/a/treasuries/t'),{ownerUid:'owner',balance:100});});
const spend=(db,id)=>{const batch=writeBatch(db);recordBalance(batch,db,'accounts/a/treasuries/t',100,20);batch.set(doc(db,'accounts/a/operations/'+id),{createdByUid:'owner',amount:80});return batch.commit();};
try {
 await seed();const results=await Promise.allSettled([spend(a,'one'),spend(b,'two')]);
 if(results.filter(x=>x.status==='fulfilled').length!==1)throw Error('Concurrent overspend accepted');
 if((await getDoc(doc(a,'accounts/a/treasuries/t'))).data().balance!==20)throw Error('Wrong balance');
 console.log('PASS server rejects concurrent batch overdraft');
 await seed();
 const grant=db=>runTransaction(db,async tx=>{const ref=doc(db,'accounts/a/treasuries/t');const snap=await tx.get(ref);if(snap.data().balance<80)throw Error('insufficient');recordBalance(tx,db,'accounts/a/treasuries/t',snap.data().balance,snap.data().balance-80,'owner',(snap.data().balanceRevision||0)+1);});
 const grants=await Promise.allSettled([grant(a),grant(b)]);
 if(grants.filter(x=>x.status==='fulfilled').length!==1)throw Error('Transaction overspend');
 console.log('PASS independent transactions retry and reject insufficient funds');
 await seed();await getDoc(doc(a,'accounts/a/treasuries/t'));await disableNetwork(a);
 const queued=spend(a,'queued').then(()=>false,e=>{if(e.code!=='permission-denied')throw e;return true;});
 await spend(b,'online');await enableNetwork(a);
 if(!await queued)throw Error('Offline overdraft accepted');
 console.log('PASS queued overdraft rejected on reconnect');
 await assertFails(updateDoc(doc(a,'accounts/a/treasuries/t'),{balance:-1}));
 await assertFails(updateDoc(doc(a,'accounts/a/treasuries/t'),{balance:NaN}));
 await assertFails(updateDoc(doc(a,'accounts/a/treasuries/t'),{balance:Infinity}));
 console.log('PASS invalid balances rejected');
} finally {await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
