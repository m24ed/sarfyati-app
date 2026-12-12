const fs = require('node:fs');
const {createRequire} = require('node:module');
const path = require('node:path');
const req = createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment, assertSucceeds, assertFails} = req('@firebase/rules-unit-testing');
const {doc, setDoc, updateDoc, deleteDoc, getDoc, getDocs, collection, serverTimestamp} = req('firebase/firestore');
(async () => {
  const env = await initializeTestEnvironment({projectId:'demo-sarfiyat-notes',
    firestore:{host:'127.0.0.1',port:8180,rules:fs.readFileSync('firestore.rules','utf8')}});
  try {
    const alice = env.authenticatedContext('alice').firestore();
    const bob = env.authenticatedContext('bob').firestore();
    const guest = env.unauthenticatedContext().firestore();
    const p = 'users/alice/notes/n';
    const data = {title:'فاتورة الكهرباء',body:'أراجع المبلغ الخميس',pinned:false,
      createdByUid:'alice',createdAt:serverTimestamp(),updatedAt:serverTimestamp()};
    await assertSucceeds(setDoc(doc(alice,p),data));
    await assertSucceeds(getDoc(doc(alice,p)));
    await assertSucceeds(getDocs(collection(alice,'users/alice/notes')));
    await assertFails(getDoc(doc(bob,p)));
    await assertFails(getDocs(collection(bob,'users/alice/notes')));
    await assertFails(getDoc(doc(guest,p)));
    await assertFails(setDoc(doc(bob,p+'2'),data));
    await assertFails(updateDoc(doc(bob,p),{title:'تعديل',updatedAt:serverTimestamp()}));
    await assertFails(deleteDoc(doc(bob,p)));
    await assertFails(setDoc(doc(alice,p+'2'),{...data,createdByUid:'bob'}));
    await assertFails(setDoc(doc(alice,p+'3'),{...data,title:''}));
    await assertFails(setDoc(doc(alice,p+'4'),{...data,body:'a'.repeat(10001)}));
    await assertFails(setDoc(doc(alice,p+'5'),{...data,accountId:'foreign'}));
    await assertFails(updateDoc(doc(alice,p),{createdByUid:'bob',updatedAt:serverTimestamp()}));
    await assertSucceeds(updateDoc(doc(alice,p),{title:'موعد المراجعة',pinned:true,updatedAt:serverTimestamp()}));
    await assertSucceeds(deleteDoc(doc(alice,p)));
    console.log('16 notes authorization checks passed');
  } finally { await env.cleanup(); }
})().catch(error => {console.error(error);process.exitCode=1;});
