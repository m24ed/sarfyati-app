const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertFails,assertSucceeds}=req('@firebase/rules-unit-testing');
const {doc,setDoc,collection,query,where,documentId,getDocs,getDoc}=req('firebase/firestore');
(async()=>{
const env=await initializeTestEnvironment({projectId:'demo-linked-accounts',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('deployment/firestore-wallet-hotfix.rules','utf8')}});
try{
await env.clearFirestore();
await env.withSecurityRulesDisabled(async c=>{for(const [p,d] of Object.entries({
 'users/client':{clientIds:{a:'c',b:'c',deleted:'old'},accountIds:['a','deleted','b','missing']},
 'accounts/a':{ownerUid:'owner'},'accounts/b':{ownerUid:'owner'},
 'accounts/private':{ownerUid:'owner'},
 'accounts/a/clients/c':{email:'client@example.test',uid:null,addedByUid:'owner'},
 'accounts/b/clients/c':{email:'client@example.test',uid:'client',addedByUid:'owner'}
}))await setDoc(doc(c.firestore(),p),d);});
const db=env.authenticatedContext('client',{email:'client@example.test',email_verified:true}).firestore();
await assertFails(getDocs(query(collection(db,'accounts'),where(documentId(),'in',['a','deleted','b','missing']))));
await assertSucceeds(getDoc(doc(db,'accounts/a')));
await assertSucceeds(getDoc(doc(db,'accounts/b')));
await assertFails(getDoc(doc(db,'accounts/deleted')));
await assertFails(getDoc(doc(db,'accounts/private')));
const isolated=await Promise.all(['a','deleted','b','missing'].map(async id=>{try {const d=await getDoc(doc(db,'accounts/'+id));return d.exists()?id:null;}catch(e){if(e.code==='permission-denied')return null;throw e;}}));
if(isolated.filter(Boolean).join(',')!=='a,b')throw Error('Isolated loading lost valid accounts');
const unverified=env.authenticatedContext('client',{email:'client@example.test',email_verified:false}).firestore();
await assertFails(getDoc(doc(unverified,'accounts/a')));
console.log('PASSED 7 linked-account access checks: reproduced mixed-ID denial; isolated valid accounts; unchanged privacy');
}finally{await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
