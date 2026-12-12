// Creates only the account-deletion index; never removes existing indexes.
const path = require('node:path');
async function main() {
  const cli=path.resolve(__dirname,'../tmp/receipt-rule-tools/node_modules/firebase-tools/lib');
  const login=require(path.join(cli,'auth'));
  const account=login.getProjectDefaultAccount(path.resolve(__dirname,'..'));
  if(!account?.tokens?.refresh_token)throw new Error('firebase-admin-login-required');
  const options={project:'sarfiyat-app',nonInteractive:true};
  login.setActiveAccount(options,account);
  await require(path.join(cli,'requireAuth')).requireAuth(options);
  const {Client}=require(path.join(cli,'apiv2'));
  const client=new Client({urlPrefix:'https://firestore.googleapis.com',apiVersion:'v1'});
  const route='projects/sarfiyat-app/databases/(default)/collectionGroups/_deletion_jobs/indexes';
  let pageToken,index;
  do {
    const result=await client.get(route,{queryParams:pageToken?{pageToken}:{},skipLog:{resBody:true}});
    index=(result.body.indexes||[]).find(i=>i.queryScope==='COLLECTION' &&
      JSON.stringify(i.fields.filter(f=>f.fieldPath!=='__name__'))===JSON.stringify([
        {fieldPath:'executionEnvironment',order:'ASCENDING'}, {fieldPath:'status',order:'ASCENDING'}]));
    pageToken=result.body.nextPageToken;
  } while(pageToken&&!index);
  if(index){console.log(JSON.stringify({existing:true,state:index.state,name:index.name}));return;}
  const result=await client.post(route,{queryScope:'COLLECTION',fields:[
    {fieldPath:'executionEnvironment',order:'ASCENDING'}, {fieldPath:'status',order:'ASCENDING'}
  ]},{skipLog:{resBody:true}});
  console.log(JSON.stringify({created:true,operation:result.body.name,done:result.body.done||false}));
}
main().catch(e=>{console.error('Index preparation failed:',e.status||e.code||'operation-failed');process.exitCode=1;});
