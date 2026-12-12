const fs = require('node:fs');
const path = require('node:path');
const req = require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertSucceeds} = req('@firebase/rules-unit-testing');
const {doc,setDoc,writeBatch,getDoc,serverTimestamp} = req('firebase/firestore');
const assert = require('node:assert/strict');
async function run(file) {
  const env=await initializeTestEnvironment({projectId:'demo-account-dec6',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync(file,'utf8')}});
  try {
    await env.clearFirestore();
    const account='accounts/a', list=account+'/lists/l', sub=list+'/sublists/s', fund=account+'/treasuries/member_member', wallet='users/member/wallets/personal';
    await env.withSecurityRulesDisabled(async ctx=>{
      const db=ctx.firestore();
      for(const [key,data] of Object.entries({
        [account]:{ownerUid:'owner',totalExpenses:0},[account+'/clients/c']:{uid:'member',email:'member@example.org',addedByUid:'owner'},
        'users/member':{clientIds:{a:'c'},accountIds:['a']},[wallet]:{balance:15,dataVersion:2},
        [list]:{total:0,createdByUid:'owner',kind:'regular',participantEmails:['member@example.org']},
        [sub]:{total:0,createdByUid:'owner',listId:'l',participantEmails:['member@example.org']}
      }))await setDoc(doc(db,key),data);
    });
    const db=env.authenticatedContext('member',{email:'member@example.org',email_verified:true}).firestore();
    await assertSucceeds(getDoc(doc(db,fund)));
    await assertSucceeds(setDoc(doc(db,fund),{balance:0,ownerUid:'member',name:'Fund'}));
    const expense=account+'/expenses/e';
    const batch=writeBatch(db);
    batch.set(doc(db,expense),{createdByUid:'member',total:20,listId:'l',sublistId:'s',kind:'regular',treasuryId:'member_member',settled:false,clientId:'c'});
    batch.update(doc(db,sub),{total:20,lastExpenseId:'e'});
    batch.update(doc(db,list),{total:20,updatedAt:serverTimestamp()});
    batch.update(doc(db,account),{totalExpenses:20});
    batch.update(doc(db,fund),{balance:-20,balanceRevision:1,lastBalanceEntryId:'entry'});
    batch.set(doc(db,fund+'/balance_entries/entry'),{actorUid:'member',previousBalance:0,balance:-20,delta:-20,revision:1,operation:'addExpense',references:[expense,list,sub,account],sourceType:'accountExpense',sourceId:'e',accountId:'a',treasuryId:'member_member',sourceUid:'member',jarId:'',createdAt:serverTimestamp()});
    await assertSucceeds(batch.commit());
    assert.equal((await getDoc(doc(db,fund))).data().balance,-20);
    const reset=writeBatch(db), tx=wallet+'/transactions/reset';
    reset.set(doc(db,tx),{title:'Reset',type:'balance_reset',amount:15,date:serverTimestamp(),createdAt:serverTimestamp()});
    reset.update(doc(db,wallet),{balance:0,balanceRevision:1,lastBalanceEntryId:'reset'});
    reset.set(doc(db,wallet+'/balance_entries/reset'),{actorUid:'member',previousBalance:15,balance:0,delta:-15,revision:1,operation:'resetWalletBalance',references:[tx],sourceType:'walletTransaction',sourceId:'reset',accountId:'',treasuryId:'',sourceUid:'member',jarId:'',createdAt:serverTimestamp()});
    await assertSucceeds(reset.commit());
    assert.equal((await getDoc(doc(db,wallet))).data().balance,0);
    console.log('PASS',file,'linked purchase, shared sublist, negative fund, wallet reset');
  }finally{await env.cleanup();}
}
(async()=>{for(const f of ['deployment/firestore-account-expenses-wallet-reset.rules','firestore.rules'])await run(f);})().catch(e=>{console.error(e);process.exitCode=1;});
