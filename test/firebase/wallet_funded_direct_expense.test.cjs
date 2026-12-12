const fs=require('node:fs'),path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertSucceeds,assertFails}=req('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,getDocs,collection,writeBatch,serverTimestamp}=req('firebase/firestore');
(async()=>{
const env=await initializeTestEnvironment({projectId:'demo-wallet-direct-expense',firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('deployment/firestore-wallet-hotfix.rules','utf8')}});
const db=env.authenticatedContext('owner',{email:'owner@example.test',email_verified:true}).firestore();
const wallet='users/owner/wallets/personal',fund='accounts/a/treasuries/t';let checks=0;
const yes=async p=>{await assertSucceeds(p);checks++;};
function balance(b,root,id,before,after,revision,sourceType,sourceId){
 b.update(doc(db,root),{balance:after,balanceRevision:revision,lastBalanceEntryId:id});
 b.set(doc(db,root+'/balance_entries/'+id),{actorUid:'owner',previousBalance:before,balance:after,delta:after-before,revision,operation:sourceType==='walletTransaction'?'transferTreasuryWallet':'addExpense',references:[],createdAt:serverTimestamp(),sourceType,sourceId,sourceUid:'owner',accountId:root===wallet?'':'a',treasuryId:root===wallet?'':'t',jarId:''});
}
try{
await env.clearFirestore();
await env.withSecurityRulesDisabled(async c=>{for(const [p,d] of Object.entries({
 'accounts/a':{ownerUid:'owner',totalExpenses:0},[fund]:{ownerUid:'owner',name:'الصندوق',balance:0},[wallet]:{balance:100,dataVersion:2},
 'accounts/a/lists/regular':{kind:'regular',createdByUid:'owner',total:0},'accounts/a/lists/private':{kind:'private',createdByUid:'owner',total:0}
}))await setDoc(doc(c.firestore(),p),d);});
let b=writeBatch(db);
b.set(doc(db,wallet+'/transactions/transfer'),{type:'transfer_to_treasury',amount:60,accountId:'a',treasuryId:'t',date:serverTimestamp(),createdAt:serverTimestamp()});
balance(b,wallet,'transfer',100,40,1,'walletTransaction','transfer');balance(b,fund,'transfer',0,60,1,'walletTransaction','transfer');
await yes(b.commit());
for(const [index,kind] of ['regular','private'].entries()){
 const id='expense'+index;b=writeBatch(db);
 b.set(doc(db,'accounts/a/expenses/'+id),{itemName:'direct',unitPrice:20,quantity:1,total:20,clientId:'',treasuryId:'t',createdByUid:'owner',listId:kind,sublistId:'',kind,settled:false,date:serverTimestamp(),createdAt:serverTimestamp(),operationId:id});
 b.update(doc(db,'accounts/a/lists/'+kind),{total:20});b.update(doc(db,'accounts/a'),{totalExpenses:(index+1)*20});
 b.set(doc(db,'accounts/a/operations/'+id),{title:'direct',amount:20,type:'debit',source:kind,createdByUid:'owner',date:serverTimestamp(),createdAt:serverTimestamp()});
 balance(b,fund,id,60-index*20,40-index*20,index+2,'accountExpense',id);await yes(b.commit());
}
if((await getDoc(doc(db,fund))).data().balance!==20||(await getDoc(doc(db,wallet))).data().balance!==40)throw Error('Incorrect funded balances');checks++;
if(!(await getDocs(collection(db,'accounts/a/clients'))).empty||!(await getDocs(collection(db,'accounts/a/advances'))).empty)throw Error('Unexpected client/advance');checks++;
const other=env.authenticatedContext('other',{email:'other@example.test',email_verified:true}).firestore();
await assertFails(setDoc(doc(other,'accounts/a/expenses/forged'),{clientId:'',createdByUid:'other',listId:'regular',kind:'regular',total:1,treasuryId:'t',settled:false}));checks++;
console.log('PASSED',checks,'wallet-funded direct expense checks: no clients or advances; regular/private expenses; stranger denied');
}finally{await env.cleanup();}
})().catch(e=>{console.error(e);process.exitCode=1;});
