const fs = require('node:fs');
const path = require('node:path');
const {createRequire} = require('node:module');
const req = createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment, assertSucceeds, assertFails} = req('@firebase/rules-unit-testing');
const {doc, setDoc, updateDoc} = req('firebase/firestore');
(async () => {
  const env = await initializeTestEnvironment({projectId:'demo-immutable', firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
  const actor = uid => env.authenticatedContext(uid,{email:uid+'@example.com',email_verified:true}).firestore();
  let passed = 0;
  const check = async (name, fn) => {await fn(); passed++; console.log('PASS',name);};
  try {
    await env.withSecurityRulesDisabled(async ctx => {
      const db=ctx.firestore();
      await setDoc(doc(db,'users/alice'),{clientIds:{a:'alice'}});
      await setDoc(doc(db,'accounts/a'),{ownerUid:'owner',totalExpenses:10});
      await setDoc(doc(db,'accounts/a/clients/alice'),{uid:'alice',email:'alice@example.com',addedByUid:'owner'});
      await setDoc(doc(db,'accounts/a/lists/l'),{createdByUid:'alice',kind:'regular',name:'List',total:10});
      await setDoc(doc(db,'accounts/a/expenses/e'),{createdByUid:'alice',listId:'l',sublistId:'',operationId:'op',total:10});
      await setDoc(doc(db,'accounts/a/advances/v'),{createdByUid:'alice',clientId:'alice',treasuryId:'t',direction:'received',operationId:'op',amount:10});
      await setDoc(doc(db,'accounts/a/operations/op'),{createdByUid:'alice',type:'credit',category:'advance_received',amount:10});
      await setDoc(doc(db,'accounts/a/treasuries/t'),{ownerUid:'alice',balance:10});
    });
    await check('legitimate list rename',()=>assertSucceeds(updateDoc(doc(actor('alice'),'accounts/a/lists/l'),{name:'Renamed'})));
    await check('legitimate expense amount edit',()=>assertSucceeds(updateDoc(doc(actor('alice'),'accounts/a/expenses/e'),{total:12})));
    for (const [ref, edits] of [
      ['lists/l',{createdByUid:'bob'}], ['lists/l',{kind:'private'}],
      ['expenses/e',{listId:'hidden'}], ['expenses/e',{sublistId:'other'}],
      ['expenses/e',{operationId:'victim'}], ['expenses/e',{createdByUid:'bob'}],
      ['advances/v',{treasuryId:'victim'}], ['advances/v',{direction:'granted'}],
      ['advances/v',{clientId:'victim'}], ['operations/op',{createdByUid:'bob'}],
      ['operations/op',{type:'debit'}], ['treasuries/t',{ownerUid:'bob'}],
    ]) await check('reject rebind '+ref+' '+Object.keys(edits)[0],()=>assertFails(updateDoc(doc(actor('alice'),'accounts/a/'+ref),edits)));
    await check('account owner cannot reassign ownership',()=>assertFails(updateDoc(doc(actor('owner'),'accounts/a'),{ownerUid:'alice'})));
    console.log('PASSED',passed);
  } finally {await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
