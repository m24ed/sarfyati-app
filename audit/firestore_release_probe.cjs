// Isolated real Firestore emulator probes, not production or physical devices.
const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment}=req('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,updateDoc,writeBatch,increment,disableNetwork,enableNetwork,getDocFromCache,terminate}=req('firebase/firestore');
(async()=>{
 const env=await initializeTestEnvironment({projectId:'demo-release-audit',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
 const clients=[];const client=()=>{const d=env.authenticatedContext('alice',{email:'alice@example.test',email_verified:true}).firestore();clients.push(d);return d;};
 const results=[];
 const record=(name,passed,evidence)=>{results.push({name,passed,evidence});console.log(JSON.stringify(results.at(-1)));};
 async function seed(){await env.clearFirestore();await env.withSecurityRulesDisabled(async ctx=>{
  const d=ctx.firestore();
  await setDoc(doc(d,'users/alice'),{clientIds:{a:'c'},accountIds:['a']});
  await setDoc(doc(d,'accounts/a'),{ownerUid:'owner',totalExpenses:0});
  await setDoc(doc(d,'accounts/a/clients/c'),{uid:'alice',email:'alice@example.test',addedByUid:'owner'});
  await setDoc(doc(d,'accounts/a/treasuries/t'),{ownerUid:'alice',balance:100});
 });}
 function spend(d,id,amount){const b=writeBatch(d);
  b.update(doc(d,'accounts/a/treasuries/t'),{balance:increment(-amount)});
  b.set(doc(d,'accounts/a/operations/'+id),{createdByUid:'alice',type:'debit',amount});return b.commit();}
 try {
  await seed();const a=client(),b=client();
  let denied=false;try{await updateDoc(doc(a,'accounts/a/treasuries/t'),{balance:1000000});}catch(e){if(e.code!=='permission-denied')throw e;denied=true;}
  record('unauthorized balance fabrication rejected',denied,{balance:(await getDoc(doc(a,'accounts/a/treasuries/t'))).data().balance});
  await seed();
  const reads=await Promise.all([getDoc(doc(a,'accounts/a/treasuries/t')),getDoc(doc(b,'accounts/a/treasuries/t'))]);
  const outcomes=await Promise.allSettled([spend(a,'one',80),spend(b,'two',80)]);
  const concurrent=(await getDoc(doc(a,'accounts/a/treasuries/t'))).data().balance;
  record('two independent clients do not overdraw',concurrent>=0,{reads:reads.map(x=>x.data().balance),finalBalance:concurrent,accepted:outcomes.filter(x=>x.status==='fulfilled').length});
  await seed();const offline=client(),online=client();
  await getDoc(doc(offline,'accounts/a/treasuries/t'));
  await disableNetwork(offline);
  let settled=false;let failure;
  const pending=spend(offline,'offline',80).then(()=>{settled=true;},e=>{settled=true;failure=e.code;});
  await new Promise(r=>setTimeout(r,300));
  const local=(await getDocFromCache(doc(offline,'accounts/a/treasuries/t'))).data().balance;
  await spend(online,'online',80);
  record('offline write stays pending until reconnect',!settled,{localBalance:local,pending:!settled});
  await enableNetwork(offline);await pending;
  const final=(await getDoc(doc(online,'accounts/a/treasuries/t'))).data().balance;
  record('reconnect preserves nonnegative funds',final>=0,{finalBalance:final,failure:failure||null});
  fs.writeFileSync('tmp/release-firestore-probe-results.json',JSON.stringify(results,null,2));
 } finally {await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
