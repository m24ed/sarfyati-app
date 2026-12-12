const fs=require('fs');const {createRequire}=require('module');const path=require('path');const req=createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertSucceeds,assertFails}=req('@firebase/rules-unit-testing');
const {doc,setDoc,updateDoc,deleteDoc,getDoc,getDocs,collection,serverTimestamp,Timestamp}=req('firebase/firestore');
(async()=>{const env=await initializeTestEnvironment({projectId:'demo-sarfiyat-notes',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});let checks=0;
try{const alice=env.authenticatedContext('alice').firestore(),bob=env.authenticatedContext('bob').firestore(),guest=env.unauthenticatedContext().firestore();
for(const kind of ['goal','challenge','task']){const p='users/alice/planner/'+kind;const data={ownerUid:'alice',kind,title:'هدف',detail:'',goalType:'saving',category:'الادخار',subcategory:'طوارئ',target:kind==='goal'?100:0,progress:0,done:false,days:[],entries:[],startsAt:Timestamp.fromDate(new Date('2026-09-01')),endsAt:Timestamp.fromDate(new Date('2026-09-07')),reminderAt:null,noteId:'',createdAt:serverTimestamp(),updatedAt:serverTimestamp()};
await assertSucceeds(setDoc(doc(alice,p),data));checks++;
await assertSucceeds(getDoc(doc(alice,p)));checks++;
for(const other of [bob,guest]){await assertFails(getDoc(doc(other,p)));await assertFails(updateDoc(doc(other,p),{done:true,updatedAt:serverTimestamp()}));await assertFails(deleteDoc(doc(other,p)));checks+=3;}
for(const change of [{ownerUid:'bob'},{title:''},{progress:-1},{progress:101},{extra:'field'},{kind:'invalid'},{createdAt:Timestamp.fromDate(new Date('2000-01-01'))}]){await assertFails(updateDoc(doc(alice,p),{...change,updatedAt:serverTimestamp()}));checks++;}
await assertSucceeds(updateDoc(doc(alice,p),{done:true,updatedAt:serverTimestamp()}));checks++;
if(kind==='goal'){await assertSucceeds(updateDoc(doc(alice,p),{progress:40,entries:[{id:'a',amount:40,date:Timestamp.now()}],updatedAt:serverTimestamp()}));checks++;}
if(kind==='challenge'){await assertFails(updateDoc(doc(alice,p),{endsAt:Timestamp.fromDate(new Date('2026-08-01')),updatedAt:serverTimestamp()}));checks++;}
if(kind==='task'){await assertSucceeds(updateDoc(doc(alice,p),{reminderAt:Timestamp.now(),updatedAt:serverTimestamp()}));checks++;}
await assertSucceeds(deleteDoc(doc(alice,p)));checks++;}
await assertSucceeds(getDocs(collection(alice,'users/alice/planner')));await assertFails(getDocs(collection(bob,'users/alice/planner')));checks+=2;
console.log(`${checks} planner rules checks passed`);
}finally{await env.cleanup();}})().catch(e=>{console.error(e);process.exitCode=1});
