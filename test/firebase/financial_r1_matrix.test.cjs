// Run using firebase emulators:exec with project demo-financial-r1.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
const req = require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment} = req('@firebase/rules-unit-testing');
const {doc, getDoc, setDoc, updateDoc, runTransaction, Timestamp, serverTimestamp} = req('firebase/firestore');
const {createMockUserToken} = req('@firebase/util');
const project = 'demo-financial-r1';
const jar = 'shared_savings/trip';
const contribution = jar + '/contributions/one';
const date = Timestamp.fromMillis(1700000000000);
const treasury = 'accounts/acct/treasuries/t';
const wallet = actor => 'users/' + actor + '/wallets/personal';
const movementId = 'savings_trip_one';
const cases = [];
const denied = {code: 'permission-denied'};

function add(name, callback) { cases.push({name, callback}); }
function entry(root, before, after, revision, operation, kind, id, actor, references) {
  return {actorUid: actor, previousBalance: before, balance: after, delta: after - before,
    revision, operation, sourceType: kind, sourceId: id, sourceUid: actor, references,
    accountId: root === treasury ? 'acct' : '', treasuryId: root === treasury ? 't' : '',
    jarId: kind === 'savings' ? 'trip' : '', createdAt: serverTimestamp()};
}

async function seed(env, records) {
  await env.withSecurityRulesDisabled(async ctx => {
    const db = ctx.firestore();
    await Promise.all(Object.entries(records).map(([key, data]) => setDoc(doc(db, key), data)));
  });
}
async function inspect(env, keys) {
  let result;
  await env.withSecurityRulesDisabled(async ctx => {
    const db = ctx.firestore();
    const docs = await Promise.all(keys.map(key => getDoc(doc(db, key))));
    result = docs.map(snap => snap.exists() ? snap.data() : null);
  });
  assert.equal(result.length, keys.length);
  return result;
}
function client(env, actor, verified = true) {
  return env.authenticatedContext(actor, {email: actor + '@example.test', email_verified: verified}).firestore();
}
async function wireFields(key, actor) {
  const url = 'http://127.0.0.1:8180/v1/projects/' + project + '/databases/(default)/documents/' + key;
  const token = createMockUserToken({sub:actor,email:actor+'@example.test',email_verified:true},project);
  const response = await fetch(url,{headers:{Authorization:'Bearer '+token}});
  assert.equal(response.status,200);
  return (await response.json()).fields;
}
async function contributionCase(env, version, input, options = {}) {
  const actor = options.actor || 'owner', root = wallet(actor);
  const movement = root + '/transactions/' + movementId, ledger = root + '/balance_entries/r1';
  const paths = [root, movement, contribution, ledger];
  const starting = options.starting ?? 100, email = actor + '@example.test';
  const participant = options.forMember ? ['email:member@example.test','member@example.test'] :
    options.virtual ? ['virtual:v', 'Guest'] : actor === 'owner'
    ? ['owner:owner', 'Owner'] : ['email:' + email, email];
  await seed(env, {[root]: {balance: starting, dataVersion: 2},
    [jar]: {ownerUid: 'owner', ownerName: 'Owner', ownerEmail: 'owner@example.test', title: 'Trip',
      purpose:'travel', detail:'', targetMinor:0, targetDate:null, createdAt:date, updatedAt:date,
      memberEmails: ['member@example.test'], virtualMembers: {v:'Guest'}, archived: !!options.archived}});
  const db = client(env, actor, options.verified ?? true);
  const pay = (inputText) => runTransaction(db, async tx => {
    const parsed = Number(inputText), minor = Math.round(parsed * 100), amount = minor / 100;
    await tx.get(doc(db, jar));
    const recorded = await tx.get(doc(db, contribution));
    if (recorded.exists()) {
      const d = recorded.data();
      if (d.amountMinor !== minor || d.participantKey !== participant[0] ||
          !d.date.isEqual(date) || d.note !== '') throw Error('contribution conflict');
      return 'duplicate';
    }
    const before = (await tx.get(doc(db, root))).get('balance');
    const after = before - amount;
    // Send the normal atomic payload to exercise rules, including business denials.
    tx.update(doc(db, root), {balance: after, balanceRevision: 1, lastBalanceEntryId: 'r1',
      lastSavingsJarId: 'trip', lastSavingsEntryId: 'one', updatedAt: serverTimestamp()});
    tx.set(doc(db, movement), {title:'تحويل إلى حصالة Trip', amount, type:'transfer_to_savings',
      source:'Trip', savingsJarId:'trip', savingsContributionId:options.staleId ? 'older' : 'one', date, createdAt: serverTimestamp(),
      ...options.movementFields});
    tx.set(doc(db, contribution), {actorUid: actor, actorName: actor, participantKey: participant[0],
      participantName: participant[1], amountMinor: minor, date, note:'', createdAt: serverTimestamp(),
      fundingOwnerUid:options.staleOwner ? 'previous' : actor, ...(options.partial ? {} : {walletTransactionId: movementId})});
    tx.set(doc(db, ledger), entry(root, before, after, 1, 'addSavingsContribution', 'savings',
      'one', actor, [movement, contribution]));
    return 'created';
  });
  const prior = await inspect(env, paths);
  const expected = version !== 'A' && (version !== 'B' || Number.isInteger(Number(input))) &&
    !options.archived && !options.forMember && !options.staleId && !options.staleOwner && !options.movementFields && !options.partial &&
    starting >= Number(input) && actor !== 'guest' && options.verified !== false;
  if (!expected) {
    await assert.rejects(pay(input), denied);
    assert.deepEqual(await inspect(env, paths), prior);
    return 'denied / 4 unchanged';
  }
  assert.equal(await pay(input), 'created');
  const final = await inspect(env, paths);
  const [w, m, c, e] = final;
  assert.equal(w.balance, starting - Number(input));
  assert.equal(w.lastBalanceEntryId, 'r1');
  assert.equal(w.balanceRevision, 1);
  assert.equal(c.amountMinor, Math.round(Number(input) * 100));
  assert.equal(m.amount, c.amountMinor / 100);
  assert.equal(c.fundingOwnerUid, actor);
  assert.equal(c.walletTransactionId, movementId);
  assert.equal(m.savingsJarId, e.jarId);
  assert.equal(m.savingsContributionId, e.sourceId);
  assert.equal(c.participantKey, participant[0]);
  assert.equal(e.previousBalance, starting);
  assert.equal(e.balance, w.balance);
  assert.equal(e.delta, w.balance - starting);
  if (['C','D','E'].includes(version) && !options.actor && !options.virtual) {
    const [wr,mr,cr,er] = await Promise.all(paths.map(key => wireFields(key,actor)));
    console.log('WIRE',input,JSON.stringify({parsed:Number(input), before:er.previousBalance,
      after:wr.balance, movement:mr.amount, contribution:cr.amountMinor, delta:er.delta}));
  }
  if (options.retry) {
    assert.equal(await pay(input), 'duplicate');
    await assert.rejects(pay('21'), /contribution conflict/);
    assert.deepEqual(await inspect(env, paths), final);
  }
  return 'accepted / 4 consistent' + (options.retry ? ' / duplicate and conflict unchanged' : '');
}
for (const input of ['20','20.25','0.01','1.10','99.99']) {
  add('owner ' + input, (env, v) => contributionCase(env, v, input, {retry:input === '20'}));
}
for (const [name, config] of Object.entries({member:{actor:'member'}, virtual:{virtual:true},
  'owner pays for real member':{forMember:true}, 'stale savings reference':{staleId:true},
  'stale funding owner':{staleOwner:true},
  insufficient:{starting:10}, archived:{archived:true}, outsider:{actor:'guest'}, unverified:{actor:'member',verified:false}})) {
  add(name, (env, v) => contributionCase(env, v, '20', config));
}

// Uses current Dart write shapes. The transfer creates entries on both roots.
async function lifecycle(env, type, linked = false, deniedScenario, keyed = false, historical = false) {
  const root = wallet('owner'), txPath = root + '/transactions/m1';
  const expense = root + '/expenses/e1', list = root + '/lists/l1';
  const operationId = keyed ? 'm1' : 'o1';
  const op = 'accounts/acct/operations/' + operationId;
  const purchase = type === 'expense', transfer = type.startsWith('transfer');
  const db = client(env, 'owner');
  await seed(env, {[root]:{balance:100,dataVersion:2}, [list]:{name:'List',total:0},
    'accounts/acct':{ownerUid:linked ? 'manager' : 'owner'}, [treasury]:{ownerUid:'owner',balance:100},
    ...(linked ? {'users/owner':{clientIds:{acct:'c'}},
      'accounts/acct/clients/c':{uid:'owner',email:'owner@example.test',addedByUid:'manager'}} : {})});
  if (historical) {
    const walletChange = type === 'transfer_from_treasury' ? 20 : -20;
    await seed(env,{[root]:{balance:100+walletChange,balanceRevision:1,dataVersion:2},
      [treasury]:{ownerUid:'owner',balance:100-walletChange,balanceRevision:1},
      [op]:{type:'transfer',amount:20,createdByUid:'owner',date},
      [txPath]:{type,amount:20,accountId:'acct',treasuryId:'t',relatedOperationId:operationId,date}});
  }
  for (const create of historical ? [false] : [true, false]) {
    const revision = create ? 1 : 2;
    const id = historical ? 'xfer2_reversed_m1' : keyed ? 'xfer2_' + (create ? 'posted_' : 'reversed_') + operationId : 'r' + revision;
    const sign = purchase || type === 'transfer_to_treasury' ? -1 : 1;
    const delta = sign * 20 * (create ? 1 : -1);
    const name = purchase ? (create ? 'addWalletExpense' : 'deleteWalletExpense')
      : create ? (transfer ? 'transferTreasuryWallet' : 'addWalletMoney') : 'deleteWalletTransaction';
    const refs = purchase ? [list, expense, txPath] : transfer ? [op,txPath] : [txPath];
    const rejectTransfer = deniedScenario && create === deniedScenario.create;
    const affected = [root, treasury, op, txPath, root+'/balance_entries/'+id, treasury+'/balance_entries/'+id];
    let before;
    if (rejectTransfer) {
      await seed(env,deniedScenario.records);
      before = await inspect(env,affected);
    }
    const attempt = runTransaction(db, async tx => {
      const w = (await tx.get(doc(db,root))).get('balance');
      // In a denial test the trusted fixture supplies the starting treasury amount.
      // This exercises commit authorization even after the client loses read access.
      const t = rejectTransfer ? before[1].balance : transfer ? (await tx.get(doc(db,treasury))).get('balance') : 0;
      function change(path, before, amount) {
        tx.update(doc(db,path), {balance:before + amount, balanceRevision:revision, lastBalanceEntryId:id});
        tx.set(doc(db,path + '/balance_entries/' + id), entry(path,before,before + amount,revision,name,
          purchase ? 'walletExpense' : 'walletTransaction',purchase ? 'e1' : 'm1','owner',refs));
      }
      change(root,w,delta);
      if (transfer) change(treasury,t,-delta);
      if (purchase) tx.update(doc(db,list),{total:create ? 20 : 0});
      if (create) {
        if (purchase) tx.set(doc(db,expense), {itemName:'Item', unitPrice:10, quantity:2,total:20,
          date,listId:'l1',sublistId:'',kind:'regular',createdByUid:'owner',partySide:'عليه',settled:false,
          walletTransactionId:'m1',createdAt:serverTimestamp()});
        if (transfer) tx.set(doc(db,op),{type:'transfer',amount:20,createdByUid:'owner',title:'Transfer',
          ...(keyed ? {transferVersion:2,status:'posted',operationId,accountId:'acct',treasuryId:'t',
            direction:type,createdAt:serverTimestamp()} : {}),
          source:'Wallet and treasury',date:serverTimestamp()});
        tx.set(doc(db,txPath), {type,amount:20,source:'List',title:'Movement',date,createdAt:serverTimestamp(),
          ...(keyed ? {transferVersion:2} : {}),
          ...(transfer ? {accountId:'acct',treasuryId:'t',relatedOperationId:operationId} : {}),
          ...(purchase ? {expenseId:'e1',listId:'l1'} : {})});
      } else {
        tx.delete(doc(db,txPath));
        if (purchase) tx.delete(doc(db,expense));
        if (keyed || historical) tx.update(doc(db,op),{status:'reversed',reversedAt:serverTimestamp(),
          ...(historical ? {legacyMovementId:'m1'} : {})});
        else if (transfer) tx.delete(doc(db,op));
      }
    });
    if (rejectTransfer) {
      await assert.rejects(attempt,denied);
      assert.deepEqual(await inspect(env,affected),before);
      return 'denied at commit / six financial documents unchanged';
    }
    await attempt;
    const [w,m,e,t,operation,p,l,counter] = await inspect(env,[root,txPath,root+'/balance_entries/'+id,
      treasury,op,expense,list,treasury+'/balance_entries/'+id]);
    assert.equal(w.balance,create ? 100 + delta : 100);
    assert.equal(w.balanceRevision,revision);
    assert.equal(w.lastBalanceEntryId,id);
    assert.equal(e.delta,delta);
    assert.equal(e.balance,w.balance);
    assert.equal(e.sourceId,purchase ? 'e1' : 'm1');
    assert.equal(!!m,create);
    if (create) assert.equal(m.amount,20);
    if (purchase) {
      assert.equal(!!p,create); assert.equal(l.total,create ? 20 : 0);
      if (create) assert.equal(m.amount,p.total);
    }
    if (transfer) {
      assert.equal(t.balance,create ? 100 - delta : 100);
      assert.equal(counter.delta,-delta); assert.equal(counter.sourceId,e.sourceId);
      assert.equal(!!operation,keyed || historical || create);
      if (historical) assert.equal(operation.legacyMovementId,'m1');
      if (keyed) assert.equal(operation.status,create ? 'posted' : 'reversed');
      if (create) assert.equal(operation.amount,m.amount);
      if (keyed) {
        // A linked user may read their own posting marker even when an
        // account operation does not yet exist. The receipt survives reversal.
        async function retryExisting(amount, direction) {
          return runTransaction(db,async tx => {
            const posted = await tx.get(doc(db,root+'/balance_entries/xfer2_posted_'+operationId));
            assert.ok(posted.exists());
            const receipt = (await tx.get(doc(db,op))).data();
            if (receipt.createdByUid !== 'owner' || receipt.amount !== amount ||
                receipt.direction !== direction || receipt.treasuryId !== 't' || receipt.accountId !== 'acct')
              throw new Error('transfer conflict');
            return receipt.status;
          });
        }
        const prior = await inspect(env,affected);
        assert.equal(await retryExisting(20,type),create ? 'posted' : 'reversed');
        await assert.rejects(retryExisting(21,type),/transfer conflict/);
        await assert.rejects(retryExisting(20,type === 'transfer_to_treasury' ?
          'transfer_from_treasury' : 'transfer_to_treasury'),/transfer conflict/);
        assert.deepEqual(await inspect(env,affected),prior);
      }
    }
  }
  return 'accepted / creation + reversal reconciled';
}
for (const type of ['deposit','transfer_from_treasury','transfer_to_treasury','expense']) {
  add(type, (env,v) => lifecycle(env,type,false,undefined,v === 'F' && type.startsWith('transfer')));
  if (type.startsWith('transfer')) add(type+' linked account', (env,v) => lifecycle(env,type,true,undefined,v === 'F'));
}
add('init and metadata', async env => {
  const db = client(env,'owner'), root = wallet('owner');
  await setDoc(doc(db,root), {balance:0,dataVersion:1});
  await updateDoc(doc(db,root), {dataVersion:2,updatedAt:serverTimestamp()});
  const [w] = await inspect(env,[root]);
  assert.equal(w.balance,0); assert.equal(w.dataVersion,2);
  return 'accepted / no ledger';
});

add('current refund of historical purchase without movement ID', async env => {
  const root = wallet('owner'), purchase = root + '/expenses/old', list = root + '/lists/l1';
  const paths = [root, purchase, list, root + '/balance_entries/refund'];
  await seed(env, {[root]:{balance:80,dataVersion:2}, [list]:{total:20},
    [purchase]:{itemName:'Historical purchase',unitPrice:20,quantity:1,total:20,listId:'l1',date}});
  const db = client(env,'owner');
  const refund = runTransaction(db,async tx => {
    const amount = (await tx.get(doc(db,purchase))).get('total');
    tx.update(doc(db,root),{balance:80+amount,balanceRevision:1,lastBalanceEntryId:'refund'});
    tx.update(doc(db,list),{total:0}); tx.delete(doc(db,purchase));
    tx.set(doc(db,paths[3]),entry(root,80,100,1,'deleteWalletExpense','walletExpense','old','owner',[purchase,list]));
  });
  await refund;
  const [w,p,l,e] = await inspect(env,paths);
  assert.equal(w.balance,100); assert.equal(p,null); assert.equal(l.total,0); assert.equal(e.delta,20);
  return 'accepted / refund with historical expense as source';
});

for (const historical of [false,true]) {
  add('edit and move purchase, historical=' + historical, async env => {
    const root = wallet('owner'), list = root+'/lists/l1', target = root+'/lists/l2';
    const purchase = root+'/expenses/e', movement = root+'/transactions/m', ledger = root+'/balance_entries/r1';
    const db = client(env,'owner');
    const records = {[root]:{balance:80,dataVersion:2}, [list]:{total:20}, [target]:{total:0},
      [purchase]:{unitPrice:10,quantity:2,total:20,listId:'l1',date,createdByUid:'owner',createdAt:date}};
    if (!historical) {
      records[purchase].walletTransactionId = 'm';
      records[movement] = {type:'expense',expenseId:'e',listId:'l1',amount:20,date,createdAt:date};
    }
    await seed(env,records);
    await runTransaction(db,async tx => {
      tx.update(doc(db,root),{balance:75,balanceRevision:1,lastBalanceEntryId:'r1'});
      tx.update(doc(db,list),{total:25}); tx.update(doc(db,purchase),{unitPrice:12.5,total:25});
      if (!historical) tx.update(doc(db,movement),{amount:25});
      tx.set(doc(db,ledger),entry(root,80,75,1,'updateWalletExpense','walletExpense','e','owner',
        historical ? [list,purchase] : [list,purchase,movement]));
    });
    await runTransaction(db,async tx => {
      tx.update(doc(db,purchase),{listId:'l2',sublistId:'',updatedAt:serverTimestamp()});
      tx.update(doc(db,list),{total:0}); tx.update(doc(db,target),{total:25});
      if (!historical) tx.update(doc(db,movement),{listId:'l2',source:'Next list'});
    });
    const [w,p,m,e,l1,l2] = await inspect(env,[root,purchase,movement,ledger,list,target]);
    assert.equal(w.balance,75); assert.equal(w.balanceRevision,1); assert.equal(e.delta,-5);
    assert.equal(p.total,25); assert.equal(p.listId,'l2');
    assert.equal(l1.total,0); assert.equal(l2.total,25);
    if (historical) assert.equal(m,null);
    else { assert.equal(m.listId,'l2'); assert.equal(m.amount,25); }
    return 'accepted / edit has one ledger; move has no balance change';
  });
}

// Only exercise denial contracts on policies expected to enforce them.
async function checkDepositContract(env, variant) {
  const root = wallet('owner'), movement = root+'/transactions/dep', ledger = root+'/balance_entries/r1';
  const keys = [root,movement,ledger];
  await seed(env,{[root]:{balance:100,dataVersion:2}});
  const prior = await inspect(env,keys);
  const db = client(env,variant === 'different owner' ? 'member' : 'owner');
  const send = runTransaction(db,async tx => {
    if (!['movement only','entry only'].includes(variant))
      tx.update(doc(db,root),{balance:120,balanceRevision:1,lastBalanceEntryId:'r1'});
    if (!['root only','entry only'].includes(variant))
      tx.set(doc(db,movement),{type:'deposit',title:'Deposit',source:'Cash',date,createdAt:serverTimestamp(),
        amount:variant === 'amount mismatch' ? 19 : 20});
    if (!['root only','movement only'].includes(variant))
      tx.set(doc(db,ledger),entry(root,100,120,1,'addWalletMoney','walletTransaction',
        variant === 'source mismatch' ? 'different' : 'dep','owner',[movement]));
  });
  await assert.rejects(send,denied);
  assert.deepEqual(await inspect(env,keys),prior);
  return 'denied / 3 unchanged';
}

async function main() {
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8180');
  const files = {A:'deployment/firestore-wallet-hotfix.rules', B:'firestore.rules',
    C:'deployment/firestore-financial-integrity-candidate.rules',
    D:'deployment/firestore-financial-integrity-candidate-d.rules',
    E:'deployment/firestore-financial-integrity-candidate-e.rules',
    F:'deployment/firestore-financial-integrity-candidate-f.rules',
    G:'deployment/firestore-financial-transition-g.rules'};
  let failures = 0;
  for (const [version,file] of Object.entries(files)) {
    const rules = fs.readFileSync(file,'utf8');
    if (version === 'A') assert.equal(crypto.createHash('sha256').update(rules).digest('hex'),
      '6a69917513b058521e5304ef248ce8a48bfb255d43b8e8125d36d1133cf0fd9f');
    const env = await initializeTestEnvironment({projectId:project,firestore:{host:'127.0.0.1',port:8180,rules}});
    try {
      if (['A','G','F'].includes(version)) {
        await env.clearFirestore();
        await seed(env,{[jar]:{ownerUid:'owner',ownerName:'Owner',archived:false}});
        const db=client(env,'owner');
        const legacy=setDoc(doc(db,contribution),{actorUid:'owner',actorName:'Owner',participantKey:'owner:owner',
          participantName:'Owner',amountMinor:2000,date,note:'',createdAt:serverTimestamp()});
        if(version==='F') await assert.rejects(legacy,denied); else await legacy;
        console.log('LEGACY savings',version,version==='F'?'denied':'accepted');
        const root = wallet('owner');
        await seed(env,{[root]:{balance:100,dataVersion:2}});
        const balanceWrite = updateDoc(doc(db,root),{balance:120});
        if (version === 'F') await assert.rejects(balanceWrite,denied); else await balanceWrite;
        const [w,e] = await inspect(env,[root,root+'/balance_entries/r1']);
        assert.equal(w.balance,version === 'F' ? 100 : 120);
        assert.equal(e,null);
        console.log('LEGACY balance without ledger',version,w.balance);
        for (const linked of [false,true]) {
          await env.clearFirestore();
          console.log('V2 lifecycle',version,linked,await lifecycle(env,'transfer_to_treasury',linked,undefined,true));
        }
      }
      if (version === 'G') {
        for (const invalid of [{partial:true}, ...[
          {date:Timestamp.fromMillis(1600000000000)}, {amount:19}, {savingsJarId:'other'}, {type:'deposit'}
        ].map(movementFields => ({movementFields}))]) {
          await env.clearFirestore();
          console.log('Funded contract',version,JSON.stringify(invalid),await contributionCase(env,version,'20',invalid));
        }
      }
      for (const {name,callback} of cases) {
        await env.clearFirestore();
        try { console.log('RESULT',version,name,await callback(env,version)); }
        catch (error) { failures++; console.error('FAILED',version,name,error); }
      }
      if (version === 'F') {
        for (const linked of [false,true]) {
          await env.clearFirestore();
          console.log('LEGACY creation',await lifecycle(env,'transfer_to_treasury',linked,{create:true,records:{}}));
          for (const type of ['transfer_to_treasury','transfer_from_treasury']) {
            await env.clearFirestore();
            console.log('LEGACY reversal',linked,type,await lifecycle(env,type,linked,undefined,false,true));
          }
        }
        for (const records of [{'users/owner':{clientIds:{}}},{[treasury]:{ownerUid:'other',balance:120,balanceRevision:1}}]) {
          await env.clearFirestore();
          console.log('LEGACY authorization',await lifecycle(env,'transfer_to_treasury',true,{create:false,records},false,true));
        }
      }
      if (['C','D','E','F'].includes(version)) {
        const roleCases = [
          {name:'owner transfer on foreign treasury',linked:false,create:true,records:{[treasury]:{ownerUid:'other',balance:100}}},
          {name:'linked transfer after account lock',linked:true,create:true,records:{'_deletion_accounts/acct':{}}},
          {name:'linked reversal after membership withdrawn',linked:true,create:false,records:{'users/owner':{clientIds:{}}}},
        ];
        for (const scenario of roleCases) {
          await env.clearFirestore();
          try { console.log('AUTHZ',version,scenario.name,await lifecycle(env,'transfer_to_treasury',scenario.linked,scenario,version==='F')); }
          catch (error) { failures++; console.error('FAILED',version,scenario.name,error); }
        }
        if (version === 'E') {
          for (const linked of [false,true]) {
            for (const direction of ['transfer_from_treasury','transfer_to_treasury']) {
              await env.clearFirestore();
              console.log('ENVELOPE',direction,linked ? 'client' : 'owner',
                await lifecycle(env,direction,linked,undefined,true));
            }
          }
          for (const scenario of roleCases) {
            await env.clearFirestore();
            console.log('ENVELOPE',scenario.name,await lifecycle(env,'transfer_to_treasury',scenario.linked,scenario,true));
          }
        }
      }
      {
        const variants = ['entry only','amount mismatch','source mismatch','different owner'];
        if (!['A','G'].includes(version)) variants.push('root only','movement only');
        for (const variant of variants) {
          await env.clearFirestore();
          try { console.log('RESULT',version,variant,await checkDepositContract(env,variant)); }
          catch (error) { failures++; console.error('FAILED',version,variant,error); }
        }
      }
    } finally { await env.cleanup(); }
  }
  // Same local policy and payment with only the four integer divisors changed.
  const local = fs.readFileSync(files.B,'utf8');
  assert.equal((local.match(/\/ 100\b/g)||[]).length,4);
  const control = await initializeTestEnvironment({projectId:project,firestore:{host:'127.0.0.1',port:8180,
    rules:local.replaceAll('/ 100','/ 100.0')}});
  try {
    await control.clearFirestore();
    console.log('CONTROL B / floating divisor only',await contributionCase(control,'control','20.25'));
  } finally { await control.cleanup(); }
  assert.equal(failures,0,'unexpected financial matrix outcomes');
}
main().catch(error => { console.error(error); process.exitCode = 1; });
