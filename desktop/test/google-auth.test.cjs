const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { createGoogleAuth } = require('../google-auth.cjs');
const { createStaticServer } = require('../static-server.cjs');

test('browser return requires the pending secret and origin, and is single use', async () => {
  let opened;
  const origin = 'http://localhost:0';
  const auth = createGoogleAuth({ origin, openExternal: url => { opened = url; } });
  const server = createStaticServer(__dirname, 0, auth.handle);
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  const submit = (body, requestOrigin = origin) => new Promise((resolve, reject) => {
    const req = http.request({ host: '127.0.0.1', port, path: '/desktop-auth/complete', method: 'POST',
      headers: { host: 'localhost:0', origin: requestOrigin, 'content-type': 'application/json' } }, res => {
      res.resume(); res.on('end', () => resolve(res.statusCode));
    });
    req.on('error', reject); req.end(JSON.stringify(body));
  });
  try {
    const result = auth.start();
    await Promise.resolve();
    assert.equal(new URL(opened).pathname, '/browser-login.html');
    const state = new URL(opened).hash.slice(1);
    const token = 'mock-google-token-for-bridge-test';
    assert.equal(await submit({ state, idToken: token }, 'https://untrusted.example'), 403);
    assert.equal(await submit({ state: '0'.repeat(64), idToken: token }), 403);
    assert.equal(await submit({ state, idToken: '' }), 400);
    assert.equal(await submit({ state, idToken: token }), 200);
    assert.equal(await result, token);
    assert.equal(await submit({ state, idToken: token }), 403);
  } finally { auth.cancel(); await new Promise(resolve => server.close(resolve)); }
});

test('cancel and expiry settle the desktop request', async () => {
  const auth = createGoogleAuth({ origin: 'http://localhost:47831', openExternal: () => {}, timeoutMs: 20 });
  const cancelled = assert.rejects(auth.start(), /إلغاء/);
  auth.cancel(); await cancelled;
  await assert.rejects(auth.start(), /مهلة/);
});

test('a browser launch failure releases the pending request', async () => {
  const auth = createGoogleAuth({ origin: 'http://localhost:47831', openExternal: () => { throw Error('launch failed'); } });
  await assert.rejects(auth.start(), /launch failed/);
});
