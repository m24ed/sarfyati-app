'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {legacyStorage,combineStorage}=require('../legacy-storage.cjs');
test('legacy storage skips only missing buckets, not access failures',async()=>{
  const absent=legacyStorage({deleteFiles:async()=>{throw {code:404};},getFiles:async()=>{throw {code:404};}});
  await absent.removePrefix('accounts/a/');await absent.assertEmpty('accounts/a/');
  const denied=legacyStorage({deleteFiles:async()=>{throw {code:403};}});
  await assert.rejects(denied.removePrefix('accounts/a/'),e=>e.code===403);
});
test('all storage backends must finish before deletion can complete',async()=>{
  const called=[];
  const both=combineStorage({removePrefix:async p=>called.push(p)},{removePrefix:async()=>{throw new Error('offline');}});
  await assert.rejects(both.removePrefix('users/u/'),/offline/);
  assert.deepEqual(called,['users/u/']);
});
