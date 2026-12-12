const fs = require('node:fs'), path = require('node:path');
const req = require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const { initializeTestEnvironment, assertFails, assertSucceeds } = req('@firebase/rules-unit-testing');
const { doc, setDoc, writeBatch, serverTimestamp, getDoc, deleteDoc, updateDoc } = req('firebase/firestore');
(async () => {
 let checks = 0;
 async function run(file, patched) {
  const env = await initializeTestEnvironment({projectId:'demo-expense-compatibility',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync(file,'utf8')}});
  try {
   await env.clearFirestore();
   const owner = env.authenticatedContext('owner',{email:'owner@example.test',email_verified:true}).firestore();
   const client = env.authenticatedContext('client',{email:'client@example.test',email_verified:true}).firestore();
   const other = env.authenticatedContext('other',{email:'other@example.test',email_verified:true}).firestore();
   await env.withSecurityRulesDisabled(async c => {
    for (const [p,d] of Object.entries({
     'accounts/a':{ownerUid:'owner',totalExpenses:0},
     'accounts/a/lists/l':{createdByUid:'owner',kind:'regular',participantEmails:['client@example.test'],total:0},
     'accounts/a/treasuries/t':{ownerUid:'owner',balance:100},
     'accounts/a/treasuries/c':{ownerUid:'client',balance:100},
     'accounts/a/clients/c':{uid:'client',email:'client@example.test',addedByUid:'owner'},
     'users/client':{clientIds:{a:'c'}}
    })) await setDoc(doc(c.firestore(),p),d);
   });
   function purchase(db,actor,treasury,id,before=100,revision=1,amount=20) {
    const b = writeBatch(db), root='accounts/a/treasuries/'+treasury;
    b.set(doc(db,'accounts/a/expenses/'+id),{createdByUid:actor,clientId:treasury==='c'?'c':'',itemName:'test',total:amount,unitPrice:amount,quantity:1,listId:'l',kind:'regular',sublistId:'',treasuryId:treasury,settled:false,operationId:id,date:serverTimestamp(),createdAt:serverTimestamp()});
    b.update(doc(db,'accounts/a/lists/l'),{total:20,updatedAt:serverTimestamp()});
    b.update(doc(db,'accounts/a'),{totalExpenses:20});
    b.set(doc(db,'accounts/a/operations/'+id),{createdByUid:actor,title:'test',amount,type:'debit',source:'test',createdAt:serverTimestamp(),date:serverTimestamp()});
    b.update(doc(db,root),{balance:before-amount,balanceRevision:revision,lastBalanceEntryId:id});
    b.set(doc(db,root+'/balance_entries/'+id),{actorUid:actor,previousBalance:before,balance:before-amount,delta:-amount,revision,operation:'addExpense',references:['accounts/a/expenses/'+id,'accounts/a/lists/l','accounts/a','accounts/a/operations/'+id],sourceType:'accountExpense',sourceId:id,accountId:'a',treasuryId:treasury,sourceUid:actor,jarId:'',createdAt:serverTimestamp()});
    return b.commit();
   }
   if (!patched) {
    await assertFails(purchase(owner,'owner','t','baseline')); checks++;
    console.log('Reproduced PERMISSION_DENIED with deployed rules'); return;
   }
   await assertSucceeds(purchase(owner,'owner','t','owner')); checks++;
   await assertSucceeds(purchase(owner,'owner','c','owner-client')); checks++;
   await assertSucceeds(purchase(client,'client','c','client',80,2)); checks++;
   await assertFails(purchase(client,'client','t','wrong-fund',80,2)); checks++;
   await assertFails(purchase(other,'other','t','stranger',80,2)); checks++;
   await assertFails(purchase(owner,'owner','t','stale',100,2)); checks++;
   await assertFails(purchase(owner,'owner','t','negative',80,2,100)); checks++;
   await assertFails(updateDoc(doc(owner,'accounts/a/treasuries/t/balance_entries/owner'),{delta:-1})); checks++;
   await assertFails(deleteDoc(doc(owner,'accounts/a/treasuries/t/balance_entries/owner'))); checks++;
   if ((await getDoc(doc(owner,'accounts/a/treasuries/t'))).data().balance!==80) throw new Error('Rejected writes changed balance');
   // Older clients' legitimate balance-only updates retain their existing access.
   await assertSucceeds(updateDoc(doc(client,'accounts/a/treasuries/c'),{balance:59})); checks++;
   if (process.env.CLIENT_ATTRIBUTION_RULES) {
    await env.withSecurityRulesDisabled(async c => {
      await setDoc(doc(c.firestore(),'accounts/a/clients/virtual'),{name:'Virtual',isVirtual:true});
      await setDoc(doc(c.firestore(),'accounts/a/lists/private'),{createdByUid:'owner',kind:'private',total:0});
    });
    const virtual={createdByUid:'owner',clientId:'virtual',listId:'private',sublistId:'',kind:'private',total:20,treasuryId:null,settled:false};
    await assertSucceeds(setDoc(doc(owner,'accounts/a/expenses/virtual'),virtual)); checks++;
    await assertFails(setDoc(doc(client,'accounts/a/expenses/forged'),{...virtual,createdByUid:'client',listId:'l',kind:'regular'})); checks++;
    await assertFails(updateDoc(doc(client,'accounts/a/expenses/client'),{clientId:'virtual'})); checks++;
    await assertFails(setDoc(doc(owner,'accounts/a/expenses/missing-client'),{...virtual,clientId:'missing'})); checks++;
    await assertSucceeds(updateDoc(doc(owner,'accounts/a/expenses/virtual'),{total:30})); checks++;
    await assertSucceeds(deleteDoc(doc(owner,'accounts/a/expenses/virtual'))); checks++;
   }
  } finally { await env.cleanup(); }
 }
 await run('tmp/expense-production.rules',false);
 await run(process.env.CLIENT_ATTRIBUTION_RULES ? 'deployment/firestore-client-attribution.rules' : 'deployment/firestore-expense-hotfix.rules',true);
 console.log('PASSED',checks,'production compatibility checks');
})().catch(e => { console.error(e); process.exitCode=1; });
