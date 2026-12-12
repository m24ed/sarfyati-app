const fs=require('node:fs'),path=require('node:path');
async function main(){
  const cli=path.resolve(__dirname,'../tmp/receipt-rule-tools/node_modules/firebase-tools/lib');
  const login=require(path.join(cli,'auth')),options={project:'sarfiyat-app',nonInteractive:true};
  const account=login.getProjectDefaultAccount(path.resolve(__dirname,'..'));
  login.setActiveAccount(options,account);await require(path.join(cli,'requireAuth')).requireAuth(options);
  const {Client}=require(path.join(cli,'apiv2'));const api=new Client({urlPrefix:'https://firebaserules.googleapis.com',apiVersion:'v1'});
  const release=await api.get('projects/sarfiyat-app/releases/cloud.firestore',{skipLog:{resBody:true}});
  const rules=await api.get(release.body.rulesetName,{skipLog:{resBody:true}});
  const source=rules.body.source.files.find(f=>f.name.endsWith('.rules')).content;
  if(process.argv.includes('--assert-current') || process.argv.includes('--assert-locks')){
    const expected=process.argv.includes('--assert-locks')?'output/account-deletion-production-locks.rules':'output/account-deletion-production-before.rules';
    if(source!==fs.readFileSync(expected,'utf8'))throw new Error('production-rules-changed');
    console.log('Production rules still match captured source');return;
  }
  fs.writeFileSync('output/account-deletion-production-before.rules',source);
  fs.writeFileSync('output/account-deletion-production-before.json',JSON.stringify({ruleset:release.body.rulesetName},null,2));
  for(const name of ['signedIn','owns','linked'])console.log(source.match(new RegExp('function '+name+'\\([^]*?\\n    }'))?.[0]);
  const pos=source.indexOf('match /accounts/');console.log(source.slice(pos,pos+1000));
}
main().catch(()=>{console.error('rules-capture-failed');process.exitCode=1;});
