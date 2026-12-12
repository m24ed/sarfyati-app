const fs=require('node:fs'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const {initializeApp,cert,deleteApp}=require('firebase-admin/app');
const {initializeFirestore}=require('firebase-admin/firestore');
const {getAuth}=require('firebase-admin/auth');
const statePath='output/account-deletion-live-fixture.json';
const endpoint='https://ovlxszhpbtzfxbocogya.supabase.co/functions/v1/account-deletion';
const receiptEndpoint='https://ovlxszhpbtzfxbocogya.supabase.co/functions/v1/receipts-storage';
async function main(){
 const credentials=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
 if(credentials.project_id!=='sarfiyat-app')throw new Error('wrong-project');
 const app=initializeApp({projectId:'sarfiyat-app',credential:cert(credentials)},'live-account-deletion');
 const db=initializeFirestore(app,{preferRest:true}),auth=getAuth(app);
 const key=fs.readFileSync('lib/firebase_options.dart','utf8').match(/apiKey: '([^']+)'/)[1];
 const token=async uid=>{
  const customToken=await auth.createCustomToken(uid);
  const response=await fetch('https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key='+key,{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({token:customToken,returnSecureToken:true})});
  const body=await response.json();if(!response.ok)throw new Error('fixture-signin-failed');return body.idToken;
 };
 const bytes=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=','base64');
 const receipt=async(method,path,jwt)=>fetch(receiptEndpoint,{method,headers:{authorization:'Bearer '+jwt,'x-receipt-path':path,'content-type':'image/png'},...(method==='POST'?{body:bytes}:{})});
 const call=async(action,accountId,jwt)=>fetch(endpoint,{method:'POST',headers:{authorization:'Bearer '+jwt,'content-type':'application/json'},body:JSON.stringify({action,accountId})});
 let s;
 try{
  if(process.argv[3]==='seed'){
   const suffix=crypto.randomUUID().replaceAll('-','');
   s={accountId:'delete_live_'+suffix,preservedId:'preserve_live_'+suffix,owner:'delete_owner_'+suffix,member:'delete_member_'+suffix};
   fs.writeFileSync(statePath,JSON.stringify(s,null,2));
   for(const uid of [s.owner,s.member])await auth.createUser({uid,email:uid+'@example.invalid',emailVerified:true});
   await db.doc('accounts/'+s.accountId).set({ownerUid:s.owner,name:'Disposable deletion fixture'});
   await db.doc('accounts/'+s.preservedId).set({ownerUid:s.owner,name:'Disposable preserved fixture'});
   await db.doc('users/'+s.owner).set({accountIds:[s.accountId,s.preservedId],clientIds:{},activeAccountId:s.accountId});
   await db.doc('users/'+s.member).set({accountIds:[s.accountId],clientIds:{[s.accountId]:'member'}});
   await db.doc(`accounts/${s.accountId}/clients/member`).set({uid:s.member,email:s.member+'@example.invalid',addedByUid:s.owner});
   await db.doc(`accounts/${s.accountId}/lists/list`).set({createdByUid:s.member,participantEmails:[]});
   await db.doc(`accounts/${s.preservedId}/lists/list`).set({createdByUid:s.owner,participantEmails:[]});
   await db.doc(`accounts/${s.accountId}/treasuries/missing/balance_entries/orphan`).set({amount:10});
   await db.doc(`accounts/${s.accountId}/expenses/e`).set({createdByUid:s.member,total:10});
   await db.doc(`account_invites/${s.accountId}`).set({accountId:s.accountId,inviterUid:s.owner,email:s.member+'@example.invalid'});
   const ownerToken=await token(s.owner),memberToken=await token(s.member);
   for(const [accountId,uid,id,jwt] of [[s.accountId,s.owner,'owner',ownerToken],[s.accountId,s.member,'member',memberToken],[s.accountId,s.owner,'orphan',ownerToken],[s.preservedId,s.owner,'keep',ownerToken]]){
    const ref=db.doc(`accounts/${accountId}/lists/list/receipts/${id}`);
    await ref.set({createdByUid:uid,status:'uploading',contentType:'image/png',size:bytes.length,name:'Test image'});
    const response=await receipt('POST',`accounts/${accountId}/lists/list/receipts/${uid}/${id}`,jwt);
    assert.equal(response.status,200,'fixture upload');
    if(id==='orphan')await ref.delete();
   }
   console.log(JSON.stringify({seeded:true,accountId:s.accountId,preservedId:s.preservedId}));return;
  }
  s=JSON.parse(fs.readFileSync(statePath,'utf8'));
  if(!/^delete_live_[a-f0-9]{32}$/.test(s.accountId)||!/^preserve_live_[a-f0-9]{32}$/.test(s.preservedId))throw new Error('unsafe-fixture-state');
  const ownerToken=await token(s.owner),memberToken=await token(s.member);
  const denied=await call('delete',s.accountId,memberToken);assert.equal(denied.status,403,'non-owner rejected');
  assert.equal((await db.doc('_deletion_accounts/'+s.accountId).get()).exists,false,'unauthorized request cannot lock');
  console.log('PASS non-owner rejected without locking');
  const accepted=await call('delete',s.accountId,ownerToken);assert.equal(accepted.status,200,'owner accepted');
  assert.equal((await call('delete',s.accountId,ownerToken)).status,200,'repeated confirmation safe');
  console.log('PASS owner confirmation accepted and idempotent');
  let previous;
  for(let i=0;i<80;i++){
   const response=await call('status',s.accountId,ownerToken);assert.equal(response.status,200);
   const {status}=await response.json();
   if(status!==previous){console.log('Deletion state: '+status);previous=status;}
   if(status==='verifying'||status==='complete'){
    assert.equal((await db.doc('accounts/'+s.accountId).get()).exists,false);
    assert.equal((await db.doc(`accounts/${s.accountId}/treasuries/missing/balance_entries/orphan`).get()).exists,false);
    assert.equal((await db.doc(`account_invites/${s.accountId}`).get()).exists,false);
    assert.equal((await db.doc('accounts/'+s.preservedId).get()).exists,true);
    assert(!(await db.doc('users/'+s.member).get()).data().accountIds.includes(s.accountId));
    assert((await auth.getUser(s.member)).uid===s.member);
    const keep=await receipt('GET',`accounts/${s.preservedId}/lists/list/receipts/${s.owner}/keep`,ownerToken);assert.equal(keep.status,200);
    assert(Buffer.from(await keep.arrayBuffer()).equals(bytes));
   }
   if(status==='complete'){
    console.log('PASS automatic second cleanup pass, recursive documents, invitation/link cleanup, participant identity and sibling image preserved');
    // Clean only the preserved fixture's known image and disposable records.
    const removed=await receipt('DELETE',`accounts/${s.preservedId}/lists/list/receipts/${s.owner}/keep`,ownerToken);assert.equal(removed.status,200);
    await db.recursiveDelete(db.doc('accounts/'+s.preservedId));
    for(const uid of [s.owner,s.member]){await db.recursiveDelete(db.doc('users/'+uid));await auth.deleteUser(uid);}
    await db.doc('_deletion_jobs/account_'+s.accountId).delete();await db.doc('_deletion_accounts/'+s.accountId).delete();
    s.complete=true;fs.writeFileSync(statePath,JSON.stringify(s,null,2));
    console.log('PASS all disposable fixtures cleaned');return;
   }
   if(status==='retry'){
    const job=(await db.doc('_deletion_jobs/account_'+s.accountId).get()).data();
    console.log('Worker retry code: '+job.errorCode);throw new Error('worker-needs-repair');
   }
   await new Promise(resolve=>setTimeout(resolve,10000));
  }
  throw new Error('automatic-completion-timeout');
 }finally{await db.terminate();await deleteApp(app);}
}
main().catch(e=>{console.error(/^[a-zA-Z0-9_/-]+$/.test(String(e.code||e.message))?e.code||e.message:'acceptance-check-failed');process.exitCode=1;});
