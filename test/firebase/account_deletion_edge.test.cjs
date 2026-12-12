const {readFileSync}=require('node:fs');
const {stripTypeScriptTypes}=require('node:module');
const vm=require('node:vm');
const assert=require('node:assert/strict');
(async()=>{
  let handler,enabled=true,worked=0,waits=0,testOnly=false;
  const jobs=new Map();
  const db={
    async listCollections(){return [];},
    doc(path){return {
      async get(){return {data:()=>jobs.get(path)};},
      async update(patch){Object.assign(jobs.get(path),patch);}
    };},
    collection(){return {
      where(){return this;},limit(){return this;},
      async get(){return {docs:[...jobs].map(([path,data])=>({id:path.split('/')[1],data:()=>data}))};}
    };}
  };
  const auth={async verifyIdToken(token,revoked){assert.equal(revoked,true);if(token==='invalid')throw {code:'auth/invalid-id-token'};return {uid:token,auth_time:1};}};
  const env={ACCOUNT_DELETION_ENABLED:'true',FIREBASE_SERVICE_ACCOUNT_JSON:JSON.stringify({project_id:'sarfiyat-app',private_key:'test-only',client_email:'test@example.invalid'}),SUPABASE_SECRET_KEYS:'{"default":"test-only"}',SUPABASE_URL:'https://example.invalid'};
  const context={Response,Date,JSON,Error,console,
    initializeApp:()=>({}),cert:x=>x,getAuth:()=>auth,
    Firestore:class {constructor(){return db;}},Storage:class {bucket(){return {}; }},
    createClient:()=>({rpc:async(name,{candidate})=>({data:candidate==='cron-only',error:null}),from:()=>({select(){return this;},eq(){return this;},async single(){return {data:{enabled,test_only:testOnly,test_account_ids:['a']},error:null};}})}),
    receiptStorage:()=>({}),legacyStorage:()=>({}),combineStorage:()=>({}),
    requestDeletion:async(db,{uid},{kind,accountId})=>{
      if(uid!=='owner')throw new Error('permission-denied');
      const key=`_deletion_jobs/account_${accountId}`;
      if(!jobs.has(key))jobs.set(key,{uid,kind,status:'pending'});
    },runDeletion:async()=>{worked++;},
    EdgeRuntime:{waitUntil(p){waits++;p.catch(()=>{});}},
    Deno:{env:{get:key=>key==='ACCOUNT_DELETION_ENABLED'?(enabled?'true':'false'):env[key]},serve:fn=>handler=fn},
  };
  const source=readFileSync('supabase/functions/account-deletion/index.ts','utf8').replace(/^import .*\n/gm,'');
  const reset=()=>vm.runInNewContext(stripTypeScriptTypes(source),{...context});
  reset();
  const call=(body,token)=>handler({method:'POST',headers:new Headers(token?{authorization:`Bearer ${token}`} :{}),json:async()=>body});
  assert.equal((await call({action:'delete',accountId:'a'})).status,401);
  assert.equal((await call({action:'delete',accountId:'a'},'invalid')).status,401);
  assert.equal((await call({action:'delete',accountId:'a'},'participant')).status,403);
  assert.equal(jobs.size,0);assert.equal(worked,0);
  assert.equal((await call({action:'delete',accountId:'../a'},'owner')).status,400);
  const accepted=await call({action:'delete',accountId:'a'},'owner');assert.equal(accepted.status,200);
  assert.equal((await accepted.json()).status,'pending');
  assert.equal(jobs.get('_deletion_jobs/account_a').executionEnvironment,'supabase');
  testOnly=true;assert.equal((await call({action:'delete',accountId:'outside_fixture'},'owner')).status,403);testOnly=false;
  assert.equal((await call({action:'status',accountId:'a'},'participant')).status,403);
  assert.equal((await call({action:'tick'},'owner')).status,401);
  const before=worked;
  assert.equal((await call({action:'tick'},'cron-only')).status,200);
  await new Promise(resolve=>setImmediate(resolve));
  assert.equal(worked,before+1);assert(waits>=2);
  jobs.set('_deletion_jobs/account_a',{uid:'owner',kind:'user',status:'pending',executionEnvironment:'supabase'});
  assert.equal((await call({action:'delete',accountId:'a'},'owner')).status,403);
  enabled=false;reset();assert.equal((await call({action:'delete',accountId:'a'},'owner')).status,503);
  assert.equal((await call({action:'health'},'owner')).status,200);
  console.log('PASS hosted handler: missing/invalid identity, non-owner, unsafe ID, durable job, private status, protected cron, wrong-kind refusal and configuration gate');
})().catch(e=>{console.error(e);process.exitCode=1;});
