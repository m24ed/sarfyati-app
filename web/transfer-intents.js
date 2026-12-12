// The SQLite WASM VFS acknowledges writes from its memory cache. Wait for a
// strict IndexedDB commit before letting the financial writer contact Firestore.
(() => {
  function open() {
    return new Promise((resolve, reject) => {
      const request = indexedDB.open('sarfiyati_transfer_intents', 1);
      request.onupgradeneeded = () => request.result.createObjectStore('pending');
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
      request.onblocked = () => reject(new Error('Transfer storage is busy'));
    });
  }

  async function change(actor, update) {
    const db = await open();
    try {
      return await new Promise((resolve, reject) => {
        const tx = db.transaction('pending', 'readwrite', {durability: 'strict'});
        const store = tx.objectStore('pending');
        const read = store.get(actor);
        let result;
        read.onsuccess = () => { result = update(read.result, store); };
        tx.oncomplete = () => resolve(result);
        tx.onabort = () => reject(tx.error || new Error('Transfer storage aborted'));
      });
    } finally {
      db.close();
    }
  }

  window.sarfiyatiTransfers = {
    reserve: (actor, encoded) => change(actor, (record, store) => {
      if (record?.pending) return record.pending;
      const {proposal, legacy} = JSON.parse(encoded);
      const useLegacy = legacy && legacy.id !== record?.retired;
      const pending = JSON.stringify(useLegacy ? legacy : proposal);
      store.put({pending, retired: record?.retired, imported: useLegacy ? legacy.id : null}, actor);
      return pending;
    }),
    finish: (actor, id) => change(actor, (record, store) => {
      if (record?.pending && JSON.parse(record.pending).id === id) {
        const retired = record.imported || record.retired;
        if (retired) store.put({retired}, actor);
        else store.delete(actor);
      }
    }),
  };
})();
