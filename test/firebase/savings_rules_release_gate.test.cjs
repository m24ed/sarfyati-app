// Run via emulators:exec. Both rulesets receive the same normal funded payment.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const req = require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment} = req('@firebase/rules-unit-testing');
const {doc, getDoc, setDoc, Timestamp, serverTimestamp, runTransaction} = req('firebase/firestore');

async function check(source, expected, amountMinor) {
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8180');
  const env = await initializeTestEnvironment({
    projectId: 'demo-savings-release-gate',
    firestore: {host: '127.0.0.1', port: 8180, rules: source},
  });
  const uid = 'owner', jar = 'shared_savings/trip', wallet = 'users/owner/wallets/personal';
  const contribution = jar+'/contributions/one', movement = wallet+'/transactions/savings_trip_one';
  const ledger = wallet+'/balance_entries/revision1';
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async ctx => {
      const db = ctx.firestore();
      await setDoc(doc(db,wallet), {balance:100, dataVersion:2});
      await setDoc(doc(db,jar), {ownerUid:uid,ownerName:'Owner',ownerEmail:'owner@example.test',
        title:'Trip',purpose:'travel',detail:'',memberEmails:[],virtualMembers:{},targetMinor:0,
        targetDate:null,archived:false,createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
    });
    const db = env.authenticatedContext(uid,{email:'owner@example.test',email_verified:true}).firestore();
    const amount=amountMinor/100;
    const pay = () => runTransaction(db, async tx => {
      assert.equal((await tx.get(doc(db,jar))).exists(),true);
      assert.equal((await tx.get(doc(db,contribution))).exists(),false);
      const balance=(await tx.get(doc(db,wallet))).get('balance');
      const date=Timestamp.fromMillis(1700000000000);
      tx.update(doc(db,wallet),{balance:balance-amount,lastSavingsJarId:'trip',lastSavingsEntryId:'one',
        balanceRevision:1,lastBalanceEntryId:'revision1',updatedAt:serverTimestamp()});
      tx.set(doc(db,movement),{title:'تحويل إلى حصالة Trip',type:'transfer_to_savings',amount:amount,
        source:'Trip',savingsJarId:'trip',savingsContributionId:'one',date,createdAt:serverTimestamp()});
      tx.set(doc(db,contribution),{actorUid:uid,actorName:'Owner',participantKey:'owner:owner',
        participantName:'Owner',amountMinor,date,note:'',createdAt:serverTimestamp(),
        fundingOwnerUid:uid,walletTransactionId:'savings_trip_one'});
      tx.set(doc(db,ledger),{actorUid:uid,previousBalance:balance,balance:balance-amount,delta:-amount,
        revision:1,operation:'addSavingsContribution',references:[movement,contribution],
        sourceType:'savings',sourceId:'one',sourceUid:uid,jarId:'trip',accountId:'',treasuryId:'',
        createdAt:serverTimestamp()});
    });
    if(expected==='accepted') await pay();
    else await assert.rejects(pay(), e=>e.code==='permission-denied');
    const balance=(await getDoc(doc(db,wallet))).get('balance');
    assert.equal(balance,expected==='accepted'?100-amount:100);
    for(const item of [movement,contribution,ledger]){
      assert.equal((await getDoc(doc(db,item))).exists(),expected==='accepted');
    }
    console.log('PASS funded contribution',expected,'amount',amount,'balance',balance,'all three records checked');
  } finally { await env.cleanup(); }
}

(async()=>{
  const snapshot=fs.readFileSync('deployment/firestore-wallet-hotfix.rules','utf8');
  assert.equal(crypto.createHash('sha256').update(snapshot).digest('hex'),
    '6a69917513b058521e5304ef248ce8a48bfb255d43b8e8125d36d1133cf0fd9f');
  await check(fs.readFileSync('firestore.rules','utf8'),'accepted',2000);
  await check(snapshot,'rejected',2000);
  await check(snapshot,'rejected',2025);
  await check(fs.readFileSync('firestore.rules','utf8'),'rejected',2025);
})().catch(e=>{console.error(e);process.exitCode=1;});
