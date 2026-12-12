'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {receiptStorage} = require('../receipt-storage.cjs');

test('storage pagination removes every owned file and preserves sibling prefixes',async()=>{
  const objects = new Set(Array.from({length:205},(_,i)=>`accounts/a/lists/l/receipts/u/${String(i).padStart(4,'0')}`));
  objects.add('accounts/ab/lists/l/receipts/v/keep');
  objects.add('accounts/ab/lists/l/receipts/u/orphan');
  const transport = async (url,request)=>{
    const body=JSON.parse(request.body);
    if(request.method==='DELETE') {for(const p of body.prefixes)objects.delete(p);return Response.json([]);}
    const prefix=body.prefix ? body.prefix+'/' : '';
    const entries=new Map();
    for(const p of objects){if(!p.startsWith(prefix))continue;const rest=p.slice(prefix.length),name=rest.split('/')[0];entries.set(name,{name,id:rest.includes('/')?null:name});}
    return Response.json([...entries.values()].sort((a,b)=>a.name.localeCompare(b.name)).slice(body.offset,body.offset+body.limit));
  };
  const storage=receiptStorage('https://example.supabase.co','test-key',transport);
  await storage.removePrefix('accounts/a/');
  await storage.assertEmpty('accounts/a/');
  assert.equal(objects.size,2);
  await storage.removeActor('u');
  assert.deepEqual([...objects],['accounts/ab/lists/l/receipts/v/keep']);
  assert.throws(()=>storage.removeObject('accounts/a/../ab/keep'),/unsafe-storage-path/);
});

test('storage errors stop cleanup rather than pretending success',async()=>{
  const storage=receiptStorage('https://example.supabase.co','test-key',async()=>new Response('',{status:503}));
  await assert.rejects(storage.removePrefix('accounts/a/'),/storage-503/);
});
