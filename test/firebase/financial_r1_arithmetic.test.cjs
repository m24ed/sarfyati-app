const assert = require('node:assert/strict');
const path = require('node:path');
const req = require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {initializeTestEnvironment} = req('@firebase/rules-unit-testing');
const {doc, setDoc} = req('firebase/firestore');

// Alcoves for the actual arithmetic expressions only. No application collections.
async function main() {
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8180');
  const env = await initializeTestEnvironment({
    projectId: 'demo-financial-r1',
    firestore: {host: '127.0.0.1', port: 8180, rules: `
      rules_version = '2';
      service cloud.firestore { match /databases/{db}/documents {
        match /arithmetic/{expr} {
          allow create, update: if request.auth != null && request.resource.data.minor is int &&
            ((expr == 'integer' && request.resource.data.minor / 100 == request.resource.data.expected) ||
             (expr == 'double' && request.resource.data.minor / 100.0 == request.resource.data.expected) ||
             (expr == 'negative' && -request.resource.data.minor / 100 == request.resource.data.expected));
        }
      } }`},
  });
  try {
    const db = env.authenticatedContext('tester').firestore();
    for (const minor of [2000, 2025, 1, 110, 9999]) {
      const major = minor / 100;
      const test = (expr, expected) => setDoc(doc(db, 'arithmetic', expr), {minor, expected});
      await test('integer', Math.trunc(major));
      await test('negative', -Math.trunc(major));
      await test('double', major);
      if (!Number.isInteger(major)) {
        await assert.rejects(test('integer', major), {code: 'permission-denied'});
      }
      console.log('ARITHMETIC', minor, 'integer division', Math.trunc(major), 'floating division', major);
    }
  } finally { await env.cleanup(); }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
