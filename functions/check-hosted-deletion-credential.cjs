const fs=require('node:fs'),crypto=require('node:crypto');
const {initializeApp,cert,deleteApp}=require('firebase-admin/app');
const {getAuth}=require('firebase-admin/auth');
async function main(){
  const credential=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
  if(credential.project_id!=='sarfiyat-app')throw new Error('wrong-project');
  const app=initializeApp({projectId:'sarfiyat-app',credential:cert(credential)},'hosted-credential-check');
  const auth=getAuth(app),uid='delete_probe_'+crypto.randomUUID().replaceAll('-','');
  const email=uid+'@example.invalid',password=crypto.randomBytes(32).toString('base64url');
  let created=false;
  try{
    await auth.createUser({uid,email,password});created=true;
    const key=fs.readFileSync('lib/firebase_options.dart','utf8').match(/apiKey: '([^']+)'/)[1];
    const signin=await fetch('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key='+key,{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({email,password,returnSecureToken:true})});
    const user=await signin.json();if(!signin.ok)throw new Error('fixture-signin-failed');
    const response=await fetch('https://ovlxszhpbtzfxbocogya.supabase.co/functions/v1/account-deletion',{method:'POST',headers:{'content-type':'application/json',authorization:'Bearer '+user.idToken},body:'{"action":"health"}'});
    const result=await response.json();console.log(JSON.stringify({status:response.status,credentials:result.credentials,enabled:result.enabled,error:result.error}));
    if(response.status!==200)throw new Error('hosted-credential-check-failed');
  }finally{if(created)await auth.deleteUser(uid);await deleteApp(app);}
}
main().catch(e=>{console.error(/^[a-zA-Z0-9_/-]+$/.test(String(e.code||e.message))?e.code||e.message:'check-failed');process.exitCode=1;});
