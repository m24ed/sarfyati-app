const fs = require('node:fs');
const path = require('node:path');
const {createRequire} = require('node:module');
const requireTools = createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment, assertSucceeds, assertFails} = requireTools('@firebase/rules-unit-testing');
const {doc, setDoc, getDoc, Timestamp} = requireTools('firebase/firestore');
const {ref, uploadBytes, getBytes, deleteObject} = requireTools('firebase/storage');

(async () => {
  const env = await initializeTestEnvironment({
    projectId: 'demo-sarfiyat-receipts',
    firestore: {host: '127.0.0.1', port: 8180, rules: fs.readFileSync('firestore.rules','utf8')},
    storage: {host: '127.0.0.1', port: 9299, rules: fs.readFileSync('storage.rules','utf8')},
  });
  let passed = 0;
  const check = async (name, fn) => { await fn(); passed++; console.log('PASS', name); };
  const ctx = (uid) => env.authenticatedContext(uid, {email: uid + '@example.com', email_verified:true});
  const owner = ctx('owner'), alice = ctx('alice'), bob = ctx('bob'), stranger = ctx('stranger');
  const meta = (uid, extra = {}) => ({
    createdByUid: uid, name: 'فاتورة', size: 4,
    contentType: 'image/jpeg', createdAt: Timestamp.now(), status: 'uploading', ...extra,
  });
  const metadataPath = 'accounts/a/lists/l/receipts/r';
  const imagePath = 'accounts/a/lists/l/receipts/alice/r';
  try {
    await env.withSecurityRulesDisabled(async admin => {
      const db = admin.firestore();
      for (const uid of ['owner','alice','bob','stranger']) {
        await setDoc(doc(db,'users/'+uid), {accountIds: uid === 'stranger' ? [] : ['a'], clientIds: {a:uid}});
      }
      await setDoc(doc(db,'accounts/a'), {ownerUid:'owner'});
      for (const uid of ['alice','bob']) await setDoc(doc(db,'accounts/a/clients/'+uid), {email:uid+'@example.com',addedByUid:'owner',uid});
      await setDoc(doc(db,'accounts/a/lists/l'), {
        createdByUid:'owner', participantEmails:['alice@example.com','bob@example.com'],
      });
      await setDoc(doc(db,'accounts/a/lists/l/sublists/s'), {
        createdByUid:'alice', participantEmails:[],
      });
      await setDoc(doc(db,'users/alice/wallets/personal'), {balance:0});
      await setDoc(doc(db,'users/alice/wallets/personal/lists/w'), {name:'Wallet'});
    });
    await check('participant can attach own receipt', () =>
      assertSucceeds(setDoc(doc(alice.firestore(),metadataPath),meta('alice'))));
    await check('cannot impersonate uploader', () =>
      assertFails(setDoc(doc(bob.firestore(),metadataPath+'2'),meta('alice'))));
    await check('unlinked user cannot attach', () =>
      assertFails(setDoc(doc(stranger.firestore(),metadataPath+'3'),meta('stranger'))));
    await check('invalid receipt metadata is rejected', () =>
      assertFails(setDoc(doc(alice.firestore(),metadataPath+'4'),meta('alice',{size:10485761}))));
    await check('owner reads participant metadata', () =>
      assertSucceeds(getDoc(doc(owner.firestore(),metadataPath))));
    await check('peer cannot read another participant receipt', () =>
      assertFails(getDoc(doc(bob.firestore(),metadataPath))));
    const jpeg = new Uint8Array([255,216,255,0]);
    await check('authorized uploader stores image', () =>
      assertSucceeds(uploadBytes(ref(alice.storage(),imagePath),jpeg,{contentType:'image/jpeg'})));
    await check('owner reads stored receipt', () =>
      assertSucceeds(getBytes(ref(owner.storage(),imagePath))));
    await check('peer cannot read image by guessing path', () =>
      assertFails(getBytes(ref(bob.storage(),imagePath))));
    await check('unauthenticated image read denied', () =>
      assertFails(getBytes(ref(env.unauthenticatedContext().storage(),imagePath))));
    await check('upload without authorized metadata denied', () =>
      assertFails(uploadBytes(ref(alice.storage(),imagePath+'missing'),jpeg,{contentType:'image/jpeg'})));
    await check('non-image upload denied', () =>
      assertFails(uploadBytes(ref(alice.storage(),imagePath),jpeg,{contentType:'application/pdf'})));
    await check('oversized image denied', () =>
      assertFails(uploadBytes(ref(alice.storage(),imagePath),new Uint8Array(10485761),{contentType:'image/jpeg'})));
    const sublistMeta = 'accounts/a/lists/l/sublists/s/receipts/rs';
    await check('sublist creator attaches own receipt', () =>
      assertSucceeds(setDoc(doc(alice.firestore(),sublistMeta),meta('alice'))));
    await check('peer cannot attach to another creator sublist', () =>
      assertFails(setDoc(doc(bob.firestore(),sublistMeta+'2'),meta('bob'))));
    await check('owner reads sublist receipt metadata', () =>
      assertSucceeds(getDoc(doc(owner.firestore(),sublistMeta))));
    const walletRootMeta = 'users/alice/wallets/personal/receipts/root';
    await check('wallet owner attaches root receipt', () =>
      assertSucceeds(setDoc(doc(alice.firestore(),walletRootMeta),meta('alice'))));
    await check('other user cannot read wallet root receipt', () =>
      assertFails(getDoc(doc(bob.firestore(),walletRootMeta))));
    const walletMeta = 'users/alice/wallets/personal/lists/w/receipts/rw';
    const walletImage = 'users/alice/wallets/personal/lists/w/receipts/alice/rw';
    await check('wallet owner attaches metadata', () =>
      assertSucceeds(setDoc(doc(alice.firestore(),walletMeta),meta('alice'))));
    await check('wallet owner uploads image', () =>
      assertSucceeds(uploadBytes(ref(alice.storage(),walletImage),jpeg,{contentType:'image/jpeg'})));
    await check('other account owner cannot read personal wallet image', () =>
      assertFails(getBytes(ref(owner.storage(),walletImage))));
    await check('peer cannot delete image', () =>
      assertFails(deleteObject(ref(bob.storage(),imagePath))));
    await env.withSecurityRulesDisabled(admin =>
      setDoc(doc(admin.firestore(),'users/alice'),{accountIds:[]}));
    await check('revoked member cannot read image', () =>
      assertFails(getBytes(ref(alice.storage(),imagePath))));
    await check('account owner can remove stored receipt', () =>
      assertSucceeds(deleteObject(ref(owner.storage(),imagePath))));
    const debt = {ownerUid:'alice', partyName:'شخص', amount:1000};
    const plan = {ownerUid:'alice', itemName:'هاتف', totalAmount:1000};
    await check('user creates own debt', () =>
      assertSucceeds(setDoc(doc(alice.firestore(),'users/alice/debts/d1'),debt)));
    await check('other user cannot read debt', () =>
      assertFails(getDoc(doc(bob.firestore(),'users/alice/debts/d1'))));
    await check('user cannot impersonate debt owner', () =>
      assertFails(setDoc(doc(alice.firestore(),'users/alice/debts/d2'),{...debt,ownerUid:'bob'})));
    await check('user creates own installment plan', () =>
      assertSucceeds(setDoc(doc(alice.firestore(),'users/alice/installments/p1'),plan)));
    await check('other user cannot read installment plan', () =>
      assertFails(getDoc(doc(bob.firestore(),'users/alice/installments/p1'))));
    console.log('Receipt and commitment rules:',passed,'checks passed');
  } finally { await env.cleanup(); }
})().catch(error => { console.error(error); process.exitCode=1; });

