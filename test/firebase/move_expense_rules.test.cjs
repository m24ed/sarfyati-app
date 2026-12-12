const fs = require('node:fs');
const path = require('node:path');
const req = require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment, assertSucceeds, assertFails} = req('@firebase/rules-unit-testing');
const {doc, setDoc, writeBatch, increment} = req('firebase/firestore');
(async () => {
  const env = await initializeTestEnvironment({projectId:'demo-move-expense',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
  const db = user => env.authenticatedContext(user,{email:user+'@example.com',email_verified:true}).firestore();
  async function seed(sublist = '') {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async c => {
      const d=c.firestore();
      await setDoc(doc(d,'accounts/a'),{ownerUid:'owner'});
      await setDoc(doc(d,'users/alice'),{clientIds:{a:'alice'}});
      await setDoc(doc(d,'accounts/a/clients/alice'),{uid:'alice',email:'alice@example.com',addedByUid:'owner'});
      for (const [id, creator, kind] of [['from','alice','regular'],['to','alice','regular'],['hidden','bob','regular'],['private','alice','private']])
        await setDoc(doc(d,'accounts/a/lists/'+id),{createdByUid:creator,kind,total:id==='from'?20:0});
      await setDoc(doc(d,'accounts/a/lists/from/sublists/s'),{createdByUid:'alice',total:20});
      await setDoc(doc(d,'accounts/a/expenses/e'),{createdByUid:'alice',listId:'from',sublistId:sublist,kind:'regular',total:20,unitPrice:10,quantity:2,operationId:'op'});
    });
  }
  function move(user, {target='to', totals=true, extra={}, sublist=false}={}) {
    const d=db(user), b=writeBatch(d);
    b.update(doc(d,'accounts/a/expenses/e'),{listId:target,sublistId:'',...extra});
    if(totals) {
      b.update(doc(d,'accounts/a/lists/from'),{total:increment(-20)});
      b.update(doc(d,'accounts/a/lists/'+target),{total:increment(20)});
    }
    if(sublist) b.update(doc(d,'accounts/a/lists/from/sublists/s'),{total:increment(-20)});
    return b.commit();
  }
  let passed=0;
  async function check(name, fn, sublist='') {await seed(sublist);await fn();console.log('PASS',name);passed++;}
  try {
    await check('creator can move with atomic totals',()=>assertSucceeds(move('alice')));
    await check('owner can move another creator purchase',()=>assertSucceeds(move('owner')));
    await check('deny move without totals',()=>assertFails(move('alice',{totals:false})));
    await check('deny hidden destination',()=>assertFails(move('alice',{target:'hidden'})));
    await check('deny different kind',()=>assertFails(move('alice',{target:'private'})));
    await check('deny stranger',()=>assertFails(move('stranger')));
    await check('deny changed price during move',()=>assertFails(move('alice',{extra:{unitPrice:99}})));
    await check('deny changed author',()=>assertFails(move('owner',{extra:{createdByUid:'owner'}})));
    await check('deny changed operation',()=>assertFails(move('alice',{extra:{operationId:'other'}})));
    await check('deny missing sublist adjustment',()=>assertFails(move('alice')),'s');
    await check('allow correct sublist adjustment',()=>assertSucceeds(move('alice',{sublist:true})),'s');
    console.log('PASSED',passed);
  } finally {await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
