const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertFails,assertSucceeds}=req('@firebase/rules-unit-testing');
const {doc,setDoc,updateDoc,deleteDoc,getDoc,writeBatch,serverTimestamp,runTransaction}=req('firebase/firestore');
const root='users/owner/wallets/personal';
let checks=0;
const yes=async p=>{await assertSucceeds(p);checks++;},no=async p=>{await assertFails(p);checks++;};
function movement(db,{id,before,after,revision=1,sourceType='walletTransaction',sourceData,sourceAction='set',actor='owner',entryOverrides={}}){
 const b=writeBatch(db),source=root+'/'+(sourceType==='walletExpense'?'expenses':'transactions')+'/'+id;
 b[sourceAction](doc(db,source),...(sourceAction==='delete'?[]:[sourceData]));
 b.set(doc(db,root),{balance:after,balanceRevision:revision,lastBalanceEntryId:id,updatedAt:serverTimestamp()}, {merge:true});
 b.set(doc(db,root+'/balance_entries/'+id),{actorUid:actor,previousBalance:before,balance:after,delta:after-before,revision,operation:sourceType==='walletExpense'?'addWalletExpense':'addWalletMoney',references:[source],sourceType,sourceId:id,accountId:'',treasuryId:'',sourceUid:'owner',jarId:'',createdAt:serverTimestamp(),...entryOverrides});
 return b.commit();
}
async function run(file,patched){
 const env=await initializeTestEnvironment({projectId:'demo-wallet-compatibility',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync(file,'utf8')}});
 try{
  await env.clearFirestore();
  const db=env.authenticatedContext('owner').firestore(),other=env.authenticatedContext('other').firestore();
  await yes(setDoc(doc(db,root),{balance:0,dataVersion:2}));
  const deposit={title:'إضافة إلى المحفظة',amount:100,type:'deposit',source:'راتب',date:serverTimestamp(),createdAt:serverTimestamp()};
  const first=()=>movement(db,{id:'first',before:0,after:100,sourceData:deposit});
  if(!patched){
   await no(first());
   if((await getDoc(doc(db,root))).data().balance!==0||(await getDoc(doc(db,root+'/transactions/first'))).exists())throw Error('Failed deposit changed data');
   checks++;
   console.log('Reproduced deployed wallet deposit PERMISSION_DENIED; balance unchanged');return;
  }
  await yes(first());
  await yes(movement(db,{id:'second',before:100,after:125,revision:2,sourceData:{...deposit,amount:25}}));
  await no(movement(other,{id:'other',before:125,after:150,revision:3,sourceData:{...deposit,amount:25},actor:'other'}));
  await no(movement(db,{id:'mismatch',before:125,after:150,revision:3,sourceData:{...deposit,amount:20}}));
  await no(movement(db,{id:'stale',before:100,after:125,revision:3,sourceData:{...deposit,amount:25}}));
  await no(movement(db,{id:'negative',before:125,after:-5,revision:3,sourceType:'walletExpense',sourceData:{total:130}}));
  await no(movement(db,{id:'revision',before:125,after:150,revision:5,sourceData:{...deposit,amount:25}}));
  await no(movement(db,{id:'forged',before:125,after:150,revision:3,sourceData:{...deposit,amount:25},entryOverrides:{sourceUid:'other'}}));
  await no(setDoc(doc(db,root+'/balance_entries/standalone'),{actorUid:'owner',balance:150}));
  await no(updateDoc(doc(db,root+'/balance_entries/first'),{delta:200}));
  await no(deleteDoc(doc(db,root+'/balance_entries/first')));
  await no(getDoc(doc(other,root+'/balance_entries/first')));
  await yes(getDoc(doc(db,root+'/balance_entries/first')));
  await yes(movement(db,{id:'purchase',before:125,after:105,revision:3,sourceType:'walletExpense',sourceData:{total:20}}));
  // Refund the same expense with a distinct immutable entry.
  const refund=writeBatch(db);
  refund.delete(doc(db,root+'/expenses/purchase'));
  refund.update(doc(db,root),{balance:125,balanceRevision:4,lastBalanceEntryId:'refund'});
  refund.set(doc(db,root+'/balance_entries/refund'),{actorUid:'owner',previousBalance:105,balance:125,delta:20,revision:4,operation:'deleteWalletExpense',references:[root+'/expenses/purchase'],sourceType:'walletExpense',sourceId:'purchase',accountId:'',treasuryId:'',sourceUid:'owner',jarId:'',createdAt:serverTimestamp()});
  await yes(refund.commit());
  await yes(runTransaction(db,async tx=>{
   const current=await tx.get(doc(db,root));
   const data=current.data(),id='transaction';
   tx.set(doc(db,root+'/transactions/'+id),{...deposit,amount:15});
   tx.update(doc(db,root),{balance:data.balance+15,balanceRevision:data.balanceRevision+1,lastBalanceEntryId:id});
   tx.set(doc(db,root+'/balance_entries/'+id),{actorUid:'owner',previousBalance:data.balance,balance:data.balance+15,delta:15,revision:data.balanceRevision+1,operation:'addWalletMoney',references:[root+'/transactions/'+id],sourceType:'walletTransaction',sourceId:id,accountId:'',treasuryId:'',sourceUid:'owner',jarId:'',createdAt:serverTimestamp()});
  }));
  if((await getDoc(doc(db,root))).data().balance!==140)throw Error('Incorrect final balance');checks++;
  await yes(updateDoc(doc(db,root),{dataVersion:2,updatedAt:serverTimestamp()}));
 }finally{await env.cleanup();}
}
(async()=>{
 if(process.argv[2]==='G'){
  await run('deployment/firestore-financial-transition-g.rules',true);
  console.log('PASSED',checks,'historical wallet compatibility checks on G');
  return;
 }
 await run('deployment/firestore-client-attribution.rules',false);
 await run('deployment/firestore-wallet-hotfix.rules',true);
 console.log('PASSED',checks,'wallet production compatibility checks');
})().catch(e=>{console.error(e);process.exitCode=1;});
