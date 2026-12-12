const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertFails,assertSucceeds}=req('@firebase/rules-unit-testing');
const {doc,collection,setDoc,updateDoc,deleteDoc,writeBatch,serverTimestamp,getDoc}=req('firebase/firestore');
(async()=>{
const env=await initializeTestEnvironment({projectId:'demo-source-binding',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
const db=env.authenticatedContext('owner',{email:'owner@example.test',email_verified:true}).firestore();
const root='accounts/a/treasuries/t',wallet='users/owner/wallets/personal';
let checks=0;const yes=async p=>{await assertSucceeds(p);checks++;},no=async p=>{await assertFails(p);checks++;};
function balance(batch,p,before,after,sourceType,sourceId,revision=1){
 const entry=doc(collection(db,p+'/balance_entries'));
 batch.update(doc(db,p),{balance:after,balanceRevision:revision,lastBalanceEntryId:entry.id});
 batch.set(entry,{actorUid:'owner',previousBalance:before,balance:after,delta:after-before,revision,
 operation:'acceptance',references:[],createdAt:serverTimestamp(),sourceType,sourceId,
 accountId:p===wallet?'':'a',treasuryId:p===wallet?'':p.split('/')[3],sourceUid:'owner',jarId:''});
}
try {
 await env.withSecurityRulesDisabled(async c=>{
  for(const [p,data] of Object.entries({
   'accounts/a':{ownerUid:'owner',totalExpenses:0},
   [root]:{ownerUid:'owner',balance:100},
   [wallet]:{balance:100,dataVersion:2},
   'accounts/a/treasuries/receiver':{ownerUid:'owner',balance:0},
   'accounts/a/lists/l':{createdByUid:'owner',kind:'private',total:0},
  }))await setDoc(doc(c.firestore(),p),data);
 });
 let b=writeBatch(db);balance(b,root,100,120,'accountExpense','missing');await no(b.commit());
 const expense=doc(db,'accounts/a/expenses/e');
 const data={createdByUid:'owner',listId:'l',sublistId:'',kind:'private',total:20,unitPrice:20,quantity:1,treasuryId:'t',settled:false};
 await no(setDoc(expense,data));
 b=writeBatch(db);b.set(expense,data);balance(b,root,100,90,'accountExpense','e');await no(b.commit());
 b=writeBatch(db);b.set(expense,data);balance(b,root,100,80,'accountExpense','e');await yes(b.commit());
 await no(updateDoc(expense,{total:30}));await no(deleteDoc(expense));
 b=writeBatch(db);balance(b,root,80,60,'accountExpense','e',2);await no(b.commit()); // unchanged source
 b=writeBatch(db);b.delete(expense);balance(b,root,80,100,'accountExpense','e',2);await yes(b.commit());
 b=writeBatch(db);balance(b,root,100,120,'accountExpense','e',3);await no(b.commit()); // refund twice
 const deposit=doc(db,'accounts/a/operations/deposit');
 b=writeBatch(db);b.set(deposit,{createdByUid:'owner',amount:10,type:'credit',category:'treasury_deposit',treasuryId:'t'});
 balance(b,root,100,110,'treasuryDeposit','deposit',3);await yes(b.commit());
 await no(deleteDoc(deposit));await no(updateDoc(deposit,{amount:20}));
 const transfer=doc(db,wallet+'/transactions/transfer');
 const transferData={type:'transfer_to_treasury',amount:25,accountId:'a',treasuryId:'t'};
 b=writeBatch(db);b.set(transfer,transferData);balance(b,wallet,100,75,'walletTransaction','transfer');await no(b.commit());
 b=writeBatch(db);b.set(transfer,transferData);balance(b,wallet,100,75,'walletTransaction','transfer');
 balance(b,root,110,135,'walletTransaction','transfer',4);await yes(b.commit());
 await no(deleteDoc(transfer));
 b=writeBatch(db);b.delete(transfer);balance(b,wallet,75,100,'walletTransaction','transfer',2);
 balance(b,root,135,110,'walletTransaction','transfer',5);await yes(b.commit());
 const advance=doc(db,'accounts/a/advances/advance'),receiver='accounts/a/treasuries/receiver';
 const advanceData={createdByUid:'owner',clientId:'client',amount:20,direction:'granted',treasuryId:'t',clientTreasuryId:'receiver'};
 b=writeBatch(db);b.set(advance,advanceData);balance(b,root,110,90,'advance','advance',6);await no(b.commit());
 b=writeBatch(db);b.set(advance,advanceData);balance(b,root,110,90,'advance','advance',6);balance(b,receiver,0,20,'advance','advance');await yes(b.commit());
 await no(updateDoc(advance,{amount:30}));await no(deleteDoc(advance));
 b=writeBatch(db);b.delete(advance);balance(b,root,90,110,'advance','advance',7);balance(b,receiver,20,0,'advance','advance',2);await yes(b.commit());
 b=writeBatch(db);b.set(advance,{...advanceData,amount:-20});balance(b,root,110,130,'advance','advance',8);await no(b.commit());
 const decimal=doc(db,'accounts/a/expenses/decimal');
 b=writeBatch(db);b.set(decimal,{...data,total:0.1,unitPrice:0.1});balance(b,root,110,109.9,'accountExpense','decimal',8);await yes(b.commit());
 b=writeBatch(db);b.delete(decimal);balance(b,root,109.9,110,'accountExpense','decimal',9);await yes(b.commit());
 b=writeBatch(db);b.set(expense,{...data,total:-10});balance(b,root,110,120,'accountExpense','e',10);await no(b.commit());
 // Owner purchases can use the account fund or a client's already-funded treasury.
 await env.withSecurityRulesDisabled(async c=>{
   await setDoc(doc(c.firestore(),'accounts/a/lists/regular'),{createdByUid:'owner',kind:'regular',total:0});
   await setDoc(doc(c.firestore(),'accounts/a/treasuries/client'),{ownerUid:'client',balance:50});
 });
 const ownerState=(await getDoc(doc(db,root))).data();
 const funded=doc(db,'accounts/a/expenses/regular');
 const purchase={...data,kind:'regular',listId:'regular',treasuryId:'t'};
 b=writeBatch(db);b.set(funded,purchase);
 balance(b,root,ownerState.balance,ownerState.balance-20,'accountExpense','regular',ownerState.balanceRevision+1);
 await yes(b.commit());
 b=writeBatch(db);b.update(funded,{treasuryId:'client'});
 balance(b,root,ownerState.balance-20,ownerState.balance,'accountExpense','regular',ownerState.balanceRevision+2);
 await no(b.commit()); // Funding move must also charge the client's treasury.
 b=writeBatch(db);b.update(funded,{treasuryId:'client'});
 balance(b,root,ownerState.balance-20,ownerState.balance,'accountExpense','regular',ownerState.balanceRevision+2);
 balance(b,'accounts/a/treasuries/client',50,30,'accountExpense','regular');
 await yes(b.commit());
 b=writeBatch(db);b.delete(funded);
 balance(b,'accounts/a/treasuries/client',30,50,'accountExpense','regular',2);
 await yes(b.commit());
 // Match addExpense's complete atomic write, including list/account totals.
 const current=(await getDoc(doc(db,root))).data();
 const full=doc(db,'accounts/a/expenses/full');
 b=writeBatch(db);
 b.set(full,{...purchase,itemName:'test purchase',date:serverTimestamp(),createdAt:serverTimestamp(),operationId:'full'});
 b.update(doc(db,'accounts/a/lists/regular'),{total:20,updatedAt:serverTimestamp()});
 b.update(doc(db,'accounts/a'),{totalExpenses:20});
 b.set(doc(db,'accounts/a/operations/full'),{title:'test purchase',amount:20,type:'debit',source:'regular',createdByUid:'owner',date:serverTimestamp(),createdAt:serverTimestamp()});
 balance(b,root,current.balance,current.balance-20,'accountExpense','full',current.balanceRevision+1);
 await yes(b.commit());
 console.log('PASSED',checks,'source binding and reversal checks');
}finally{await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
