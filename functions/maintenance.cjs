'use strict';
// Local administrative runner. No Cloud Functions, billing or scheduler needed.
// A plan is read-only. Applying requires an explicit verified support request.
const fs=require('node:fs');
const path=require('node:path');
const {initializeApp,deleteApp}=require('firebase-admin/app');
const {Firestore}=require('firebase-admin/firestore');
const {getAuth}=require('firebase-admin/auth');
const {Storage}=require('@google-cloud/storage');
const {requestDeletion,runDeletion}=require('./deletion.cjs');
const {receiptStorage}=require('./receipt-storage.cjs');
const {legacyStorage,combineStorage}=require('./legacy-storage.cjs');

async function credentials() {
  const cli=path.resolve(__dirname,'../tmp/receipt-rule-tools/node_modules/firebase-tools/lib');
  const login=require(path.join(cli,'auth'));
  const api=require(path.join(cli,'api'));
  const account=login.getProjectDefaultAccount(path.resolve(__dirname,'..'));
  if(!account?.tokens?.refresh_token)throw new Error('firebase-admin-login-required');
  const credential={getAccessToken:async()=>{
    const token=await login.getAccessToken(account.tokens.refresh_token,['https://www.googleapis.com/auth/cloud-platform','https://www.googleapis.com/auth/firebase']);
    return {access_token:token.access_token,expires_in:token.expires_in||3600};
  }};
  // Reuse the developer's existing CLI login in memory; do not generate or
  // write a service-account private key, refresh token, or password to disk.
  const googleCredentials={
    type:'authorized_user',client_id:api.clientId(),client_secret:api.clientSecret(),
    refresh_token:account.tokens.refresh_token,
  };
  const db=new Firestore({projectId:'sarfiyat-app',preferRest:true,credentials:googleCredentials});
  const bucket=new Storage({projectId:'sarfiyat-app',credentials:googleCredentials}).bucket('sarfiyat-app.firebasestorage.app');
  return {db,bucket,credential,cli,login,account};
}

async function assertLocksDeployed(c) {
  const options={project:'sarfiyat-app',nonInteractive:true};
  c.login.setActiveAccount(options,c.account);
  await require(path.join(c.cli,'requireAuth')).requireAuth(options);
  const {Client}=require(path.join(c.cli,'apiv2'));
  const api=new Client({urlPrefix:'https://firebaserules.googleapis.com',apiVersion:'v1'});
  const release=await api.get('projects/sarfiyat-app/releases/cloud.firestore',{skipLog:{resBody:true}});
  const rules=await api.get(release.body.rulesetName,{skipLog:{resBody:true}});
  const actual=rules.body.source.files.find(f=>f.name.endsWith('.rules'))?.content;
  const expected=fs.readFileSync(path.resolve(__dirname,'../firestore.rules'),'utf8');
  if(!actual || actual.replace(/\s/g,'')!==expected.replace(/\s/g,''))throw new Error('deletion-lock-rules-not-deployed');
}

async function main(args=process.argv.slice(2)) {
  const [command,...rest]=args;
  if(!command || command==='help'){
    console.log('Read-only: node functions/maintenance.cjs plan --uid UID [--account ACCOUNT_ID]');
    console.log('Read-only connectivity: node functions/maintenance.cjs check');
    console.log('Apply verified support request: apply --uid UID [--account ACCOUNT_ID] --confirm-user UID --receipt-handler-verified');
    console.log('Resume after >=10 minutes: resume --job JOB_ID --confirm-user UID --receipt-handler-verified');
    console.log('Application also requires RECEIPTS_SERVICE_ROLE_KEY in the environment and matching deployed lock rules.');
    return;
  }
  if(!['check','plan','apply','resume'].includes(command))throw new Error('invalid-command');
  const value=flag=>{const i=rest.indexOf(flag);return i<0?undefined:rest[i+1];};
  const valid=value=>typeof value==='string'&&/^[A-Za-z0-9_-]{1,256}$/.test(value);
  const uid=value('--uid'),accountId=value('--account'),jobId=value('--job');
  if(['plan','apply'].includes(command)&&!valid(uid))throw new Error('uid-required');
  if(accountId&&!valid(accountId))throw new Error('invalid-account');
  if(command==='resume'&&!valid(jobId))throw new Error('job-required');
  // Check missing configuration before acquiring any credentials or mutating.
  if(['apply','resume'].includes(command)&&(!process.env.RECEIPTS_SERVICE_ROLE_KEY||!rest.includes('--receipt-handler-verified'))){
    throw new Error('storage-secret-and-tested-receipt-handler-required');
  }
  const c=await credentials();
  const app=initializeApp({projectId:'sarfiyat-app',credential:c.credential},'local-maintenance');
  try {
    const auth=getAuth(app),db=c.db;
    if(command==='check'){
      await db.listCollections();
      await auth.listUsers(1); // Only report connectivity, never user contents.
      const [bucketExists]=await c.bucket.exists();
      console.log(JSON.stringify({firestore:'connected',auth:'connected',legacyBucketExists:bucketExists,readOnly:true}));
      return;
    }
    if(command==='plan'){
      const user=await auth.getUser(uid);
      const accounts=(await db.collection('accounts').where('ownerUid','==',uid).get()).docs.map(d=>d.id);
      const jars=(await db.collection('shared_savings').where('ownerUid','==',uid).get()).docs.map(d=>d.id);
      if(accountId&&!accounts.includes(accountId))throw new Error('not-account-owner');
      console.log(JSON.stringify({project:'sarfiyat-app',uid,identityExists:!!user,
        mode:accountId?'financial-account':'user',accounts:accountId?[accountId]:accounts,
        savingsJars:accountId?[]:jars,deleteParticipantIdentities:false,readOnly:true},null,2));
      return;
    }
    const job=command==='resume'?await db.doc(`_deletion_jobs/${jobId}`).get():null;
    const expectedUid=command==='resume'?job.data()?.uid:uid;
    if(!expectedUid||value('--confirm-user')!==expectedUid)throw new Error('verified-request-confirmation-required');
    await assertLocksDeployed(c);
    const storage=combineStorage(
      receiptStorage('https://ovlxszhpbtzfxbocogya.supabase.co',process.env.RECEIPTS_SERVICE_ROLE_KEY),
      legacyStorage(c.bucket),
    );
    const target=command==='resume'?jobId:await requestDeletion(db,{uid,authTime:Date.now()/1000},
      accountId?{kind:'account',accountId}:{kind:'user'});
    await runDeletion(db,auth,storage,target);
    console.log(JSON.stringify({jobId:target,status:(await db.doc(`_deletion_jobs/${target}`).get()).data().status}));
  } finally {await c.db.terminate();await deleteApp(app);}
}
if(require.main===module)main().catch(e=>{
  const candidate=String(e.code||e.message||'operation-failed');
  const safeCode=/^[a-zA-Z0-9_/-]{1,100}$/.test(candidate)?candidate:'operation-failed';
  console.error('Maintenance stopped:',safeCode);process.exitCode=1;
});
module.exports={main};
