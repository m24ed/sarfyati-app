const fs=require('fs'),path=require('path');const {createRequire}=require('module');const req=createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment,assertSucceeds,assertFails}=req('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,getDocs,collection,query,where,updateDoc,deleteDoc,serverTimestamp,Timestamp,runTransaction}=req('firebase/firestore');
// Default replays the original 53 checks. Candidate runs use the four
// funding fields and wallet dataVersion from the R2 current-writer fixture.
const target = process.argv[2] || 'local';
const ruleFiles = new Map([
  ['local','firestore.rules'],
  ['C','deployment/firestore-financial-integrity-candidate.rules'],
  ['D','deployment/firestore-financial-integrity-candidate-d.rules'],
  ['E','deployment/firestore-financial-integrity-candidate-e.rules'],
  ['F','deployment/firestore-financial-integrity-candidate-f.rules'],
  ['G','deployment/firestore-financial-transition-g.rules'],
]);
if (!ruleFiles.has(target)) throw new Error('Unknown rules candidate');
const currentWriter = target !== 'local';
(async()=>{const env=await initializeTestEnvironment({projectId:'demo-sarfiyat-savings-'+target.toLowerCase(),firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync(ruleFiles.get(target),'utf8')}});let checks=0;
const ok=async p=>{await assertSucceeds(p);checks++},no=async p=>{await assertFails(p);checks++};
try{
const alice=env.authenticatedContext('alice',{email:'alice@example.com',email_verified:true}).firestore();
const bob=env.authenticatedContext('bob',{email:'Bob@example.com',email_verified:true}).firestore();
const eve=env.authenticatedContext('eve',{email:'eve@example.com',email_verified:true}).firestore();
const unverified=env.authenticatedContext('unverified',{email:'bob@example.com',email_verified:false}).firestore();
const anon=env.unauthenticatedContext().firestore();const p='shared_savings/trip';
const jar={ownerUid:'alice',ownerName:'أحمد',ownerEmail:'alice@example.com',title:'سفرة',detail:'',purpose:'travel',targetMinor:1000000,targetDate:null,memberEmails:[],virtualMembers:{},archived:false,createdAt:serverTimestamp(),updatedAt:serverTimestamp()};
await ok(getDoc(doc(alice,p))); // New jar transaction can read a missing document.
await ok(setDoc(doc(alice,p),jar));
await no(setDoc(doc(bob,'shared_savings/stolen'),jar));await no(setDoc(doc(alice,'shared_savings/prefilled'),{...jar,memberEmails:['bob@example.com']}));
await ok(getDoc(doc(alice,p)));await no(getDoc(doc(bob,p)));await no(getDoc(doc(eve,p)));await no(getDoc(doc(anon,p)));
await ok(updateDoc(doc(alice,p),{memberEmails:['bob@example.com'],virtualMembers:{v1:'سارة'},updatedAt:serverTimestamp()}));
await ok(getDoc(doc(bob,p)));await no(getDoc(doc(unverified,p)));
await ok(getDocs(query(collection(bob,'shared_savings'),where('memberEmails','array-contains','bob@example.com'))));
await ok(getDocs(query(collection(alice,'shared_savings'),where('ownerUid','==','alice'))));await no(getDocs(collection(bob,'shared_savings')));
for(const change of [{title:'changed'},{memberEmails:['eve@example.com']},{virtualMembers:{v2:'new'}},{ownerUid:'bob'},{archived:true}])await no(updateDoc(doc(bob,p),{...change,updatedAt:serverTimestamp()}));
await no(updateDoc(doc(alice,p),{ownerUid:'bob',updatedAt:serverTimestamp()}));await no(updateDoc(doc(alice,p),{ownerEmail:'other@example.com',updatedAt:serverTimestamp()}));
const contribution={actorUid:'bob',actorName:'باسم',participantKey:'email:bob@example.com',participantName:'bob@example.com',amountMinor:50000,date:Timestamp.fromDate(new Date('2026-01-01')),note:'',createdAt:serverTimestamp()};
const cp=p+'/contributions/one';
const identities=new Map([[alice,'alice'],[bob,'bob'],[eve,'eve'],[unverified,'unverified']]);
await env.withSecurityRulesDisabled(async c=>{for(const id of identities.values())await setDoc(doc(c.firestore(),'users/'+id+'/wallets/personal'),{balance:10000,...(currentWriter ? {dataVersion:2} : {})});});
async function fund(ref,data){
 const db=ref.firestore,id=[...identities].find(([client])=>client===db||client._delegate===db)?.[1],root='users/'+id+'/wallets/personal',entryId=ref.id,transactionId='savings_trip_'+entryId;
 return runTransaction(db,async tx=>{
 const current=(await tx.get(doc(db,root))).data(),amount=data.amountMinor/100,revision=(current.balanceRevision||0)+1,ledgerId='entry_'+entryId;
 tx.update(doc(db,root),{balance:current.balance-amount,balanceRevision:revision,lastBalanceEntryId:ledgerId,
   ...(currentWriter ? {lastSavingsJarId:'trip',lastSavingsEntryId:entryId} : {})});
 tx.set(doc(db,root+'/balance_entries/'+ledgerId),{actorUid:id,previousBalance:current.balance,balance:current.balance-amount,delta:-amount,revision,operation:'addSavingsContribution',references:[],createdAt:serverTimestamp(),sourceType:'savings',sourceId:entryId,accountId:'',treasuryId:'',sourceUid:id,jarId:'trip'});
 tx.set(doc(db,root+'/transactions/'+transactionId),{type:'transfer_to_savings',amount,savingsJarId:'trip',savingsContributionId:entryId,
   ...(currentWriter ? {date:data.date,createdAt:serverTimestamp()} : {})});
 tx.set(ref,{...data,fundingOwnerUid:id,walletTransactionId:transactionId});
 });
}
const legacyWrite=setDoc(doc(bob,p+'/contributions/unfunded'),contribution);
if(target==='G') await ok(legacyWrite); else await no(legacyWrite);
await ok(getDoc(doc(bob,cp)));await ok(fund(doc(bob,cp),contribution));await ok(getDocs(collection(alice,p+'/contributions')));
await no(fund(doc(unverified,p+'/contributions/bad'),{...contribution,actorUid:'unverified'}));await no(fund(doc(eve,p+'/contributions/bad'),{...contribution,actorUid:'eve'}));
for(const fields of [{actorUid:'alice'},{amountMinor:0},{amountMinor:-100},{amountMinor:1.5},{participantKey:'virtual:v1',participantName:'سارة'},{participantKey:'owner:alice',participantName:'أحمد'},{participantName:'مزور'},{date:Timestamp.fromDate(new Date('2120-01-01'))},{extra:'field'}])await no(fund(doc(bob,p+'/contributions/invalid'),{...contribution,...fields}));
await no(updateDoc(doc(bob,cp),{amountMinor:100}));await no(deleteDoc(doc(bob,cp)));await no(deleteDoc(doc(alice,cp)));await no(updateDoc(doc(alice,cp),{amountMinor:100}));
await ok(fund(doc(alice,p+'/contributions/virtual'),{...contribution,actorUid:'alice',actorName:'أحمد',participantKey:'virtual:v1',participantName:'سارة'}));
await ok(fund(doc(alice,p+'/contributions/self'),{...contribution,actorUid:'alice',actorName:'أحمد',participantKey:'owner:alice',participantName:'أحمد'}));
await no(fund(doc(alice,p+'/contributions/fake'),{...contribution,actorUid:'alice',participantKey:'virtual:unknown',participantName:'وهمي'}));
await ok(updateDoc(doc(alice,p),{archived:true,updatedAt:serverTimestamp()}));await no(fund(doc(bob,p+'/contributions/archived'),contribution));await no(fund(doc(alice,p+'/contributions/archived'),{...contribution,actorUid:'alice'}));
await ok(updateDoc(doc(alice,p),{archived:false,updatedAt:serverTimestamp()}));
await ok(updateDoc(doc(alice,p),{memberEmails:[],updatedAt:serverTimestamp()}));await no(getDoc(doc(bob,p)));await no(getDoc(doc(bob,cp)));await no(fund(doc(bob,p+'/contributions/revoked'),contribution));await ok(getDoc(doc(alice,cp)));await no(deleteDoc(doc(alice,p)));
console.log(`${checks} shared savings authorization checks passed`);
}finally{await env.cleanup();}})().catch(e=>{console.error(e);process.exitCode=1});
