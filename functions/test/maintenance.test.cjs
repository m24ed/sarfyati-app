'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {main}=require('../maintenance.cjs');
test('malformed request is rejected before credentials or network access',async()=>{
  await assert.rejects(main(['apply','--uid','../victim']),/uid-required/);
  await assert.rejects(main(['resume','--job','../job']),/job-required/);
});
test('deletion cannot start without a verified receipt deployment',async()=>{
  await assert.rejects(main(['apply','--uid','example','--confirm-user','example']),/storage-secret-and-tested-receipt-handler-required/);
});
