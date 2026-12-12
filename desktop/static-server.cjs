const http = require('node:http');
const fs = require('node:fs/promises');
const path = require('node:path');

const mime = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm',
  '.png': 'image/png', '.svg': 'image/svg+xml', '.jpg': 'image/jpeg',
  '.ttf': 'font/ttf', '.otf': 'font/otf', '.woff2': 'font/woff2',
};

function createStaticServer(root, port = 47831, authHandler) {
  const base = path.resolve(root);
  return http.createServer(async (request, response) => {
    if (request.headers.host !== `localhost:${port}`) {
      response.writeHead(403).end(); return;
    }
    if (authHandler && await authHandler(request, response)) return;
    if (!['GET', 'HEAD'].includes(request.method)) {
      response.writeHead(405).end(); return;
    }
    try {
      const pathname = decodeURIComponent(new URL(request.url, `http://localhost:${port}`).pathname);
      const filename = path.resolve(base, '.' + (pathname === '/' ? '/index.html' : pathname));
      if (!filename.startsWith(base + path.sep)) {
        response.writeHead(403).end(); return;
      }
      const data = await fs.readFile(filename);
      response.writeHead(200, {
        'Content-Type': mime[path.extname(filename)] || 'application/octet-stream',
        'X-Content-Type-Options': 'nosniff',
        ...(pathname === '/browser-login.html' ? {
          'Cross-Origin-Opener-Policy': 'same-origin-allow-popups',
        } : {
          'Cross-Origin-Opener-Policy': 'same-origin',
          'Cross-Origin-Embedder-Policy': 'credentialless',
        }),
        'Cache-Control': 'no-cache',
      });
      response.end(request.method === 'HEAD' ? undefined : data);
    } catch {
      response.writeHead(404).end();
    }
  });
}
module.exports = { createStaticServer };
