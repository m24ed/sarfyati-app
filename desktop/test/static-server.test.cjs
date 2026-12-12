const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const http = require('node:http');
const { createStaticServer } = require('../static-server.cjs');

test('serves bundled assets, rejects foreign hosts, traversal and writes', async () => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'sarfiyat-server-'));
  await fs.writeFile(path.join(root, 'index.html'), 'Sarfiyat');
  await fs.writeFile(path.join(root, 'sqlite3.wasm'), 'wasm');
  const server = createStaticServer(root, 0);
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  function request(url, host = 'localhost:0', method = 'GET') {
    return new Promise((resolve, reject) => {
      const req = http.request({ host: '127.0.0.1', port, path: url, method, headers: { host } }, res => {
        let body = '';
        res.on('data', chunk => body += chunk);
        res.on('end', () => resolve({ status: res.statusCode, body, headers: res.headers }));
      });
      req.on('error', reject); req.end();
    });
  }
  try {
    assert.equal((await request('/')).body, 'Sarfiyat');
    assert.equal((await request('/sqlite3.wasm')).headers['content-type'], 'application/wasm');
    assert.equal((await request('/', 'evil.example')).status, 403);
    assert.equal((await request('/%2e%2e%2fpackage.json')).status, 403);
    assert.equal((await request('/', 'localhost:0', 'POST')).status, 405);
    assert.equal((await request('/missing')).status, 404);
  } finally {
    await new Promise(resolve => server.close(resolve));
    await fs.rm(root, { recursive: true });
  }
});
