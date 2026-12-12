'use strict';

// Service-role key stays in Secret Manager, never in Flutter or logs.
function receiptStorage(baseUrl, serviceKey, fetcher = fetch) {
  const origin = new URL(baseUrl);
  if (origin.protocol !== 'https:' || !serviceKey) throw new Error('invalid-storage-config');
  const call = async (route, body, method = 'POST') => {
    const result = await fetcher(`${origin.origin}/storage/v1/${route}`, {
      method, headers: {authorization: `Bearer ${serviceKey}`, apikey: serviceKey, 'content-type':'application/json'},
      body: JSON.stringify(body), signal: AbortSignal.timeout(30000),
    });
    if (!result.ok) throw new Error(`storage-${result.status}`);
    return result.json();
  };
  const safe = path => {
    if (typeof path !== 'string' || !/^(accounts|users)\/[A-Za-z0-9_-]+\//.test(path) || path.split('/').some(p => p === '..' || p === '.')) {
      throw new Error('unsafe-storage-path');
    }
    return path;
  };
  async function* files(prefix) {
    let offset = 0;
    while (true) {
      const page = await call('object/list/receipts', {prefix:prefix.replace(/\/$/, ''), limit:100, offset, sortBy:{column:'name',order:'asc'}});
      if (!Array.isArray(page)) throw new Error('invalid-storage-list');
      for (const entry of page) {
        if (!entry.name || entry.name.includes('/') || ['.','..'].includes(entry.name)) throw new Error('invalid-storage-entry');
        const path = `${prefix}${entry.name}`;
        if (entry.id == null) yield* files(`${path}/`);
        else yield path;
      }
      if (page.length < 100) return;
      offset += page.length;
    }
  }
  const removeObject = path => call('object/receipts', {prefixes:[safe(path)]}, 'DELETE');
  async function removeMatching(prefix, accept) {
    // Collect before deletion: offsets must not skip objects as pages shrink.
    const paths = [];
    for await (const path of files(prefix)) if (accept(path)) paths.push(safe(path));
    for (let i=0;i<paths.length;i+=100) await call('object/receipts', {prefixes:paths.slice(i,i+100)}, 'DELETE');
  }
  return {
    removeObject,
    removePrefix: prefix => removeMatching(safe(prefix), () => true),
    removeActor: uid => {
      if (!/^[A-Za-z0-9_-]{1,128}$/.test(uid)) throw new Error('invalid-uid');
      return removeMatching('accounts/', path => path.includes(`/receipts/${uid}/`));
    },
    assertEmpty: async prefix => {
      for await (const path of files(safe(prefix))) { if (path) throw new Error('storage-not-empty'); }
    },
  };
}
module.exports = {receiptStorage};
