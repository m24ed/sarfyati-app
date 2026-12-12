// Seed dedicated demo identities and pre-existing records before the Dart smoke.
const assert = require('node:assert/strict');
const path = require('node:path');
const req = require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment} = req('@firebase/rules-unit-testing');
const {doc,setDoc,Timestamp} = req('firebase/firestore');
const project = 'demo-financial-r23';
async function seed() {
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:8180');
  assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST,'127.0.0.1:9099');
  const env = await initializeTestEnvironment({projectId:project,firestore:{host:'127.0.0.1',port:8180}});
  try {
    for (const platform of ['android','desktop']) for (const role of ['owner','linked']) {
      const actor = platform+'_'+role, account = actor+'_account', email = actor+'@example.test';
      const response = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/projects/'+project+'/accounts',{
        method:'POST',headers:{Authorization:'Bearer owner','Content-Type':'application/json'},
        body:JSON.stringify({localId:actor,email,emailVerified:true,password:'demo-runtime-password'})});
      assert.equal(response.status,200,await response.text());
      await env.withSecurityRulesDisabled(async ctx => {
        const db=ctx.firestore(), root='users/'+actor+'/wallets/personal', a='accounts/'+account;
        const ownerUid=role==='linked' ? 'manager' : actor;
        const date=Timestamp.fromMillis(1700000000000);
        const records={
          [a]:{ownerUid},[a+'/treasuries/t']:{ownerUid:actor,balance:100},
          [root]:{balance:100,dataVersion:2},['users/'+actor]:{clientIds:{[account]:'c'}},
          [a+'/clients/c']:{uid:actor,email,addedByUid:ownerUid},
          [root+'/transactions/old']:{type:'transfer_to_treasury',amount:5,accountId:account,treasuryId:'t',
            relatedOperationId:'oldOperation',date,createdAt:date},
          [a+'/operations/oldOperation']:{type:'transfer',amount:5,createdByUid:actor,date},
        };
        for(const [key,data] of Object.entries(records)) await setDoc(doc(db,key),data);
      });
    }
  } finally { await env.cleanup(); }
}
seed().catch(e=>{console.error(e);process.exitCode=1;});
