const { randomBytes, timingSafeEqual } = require('node:crypto');

function createGoogleAuth({ openExternal, origin, timeoutMs = 180000 }) {
  let pending;
  const cancel = () => {
    if (!pending) return;
    clearTimeout(pending.timer);
    pending.reject(new Error('تم إلغاء تسجيل الدخول'));
    pending = undefined;
  };
  function start() {
    cancel();
    const state = randomBytes(32).toString('hex');
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        pending = undefined;
        reject(new Error('انتهت مهلة تسجيل الدخول؛ حاول مجددًا'));
      }, timeoutMs);
      pending = { state, resolve, reject, timer };
      Promise.resolve().then(() => openExternal(`${origin}/browser-login.html#${state}`)).catch(error => {
        clearTimeout(timer); pending = undefined; reject(error);
      });
    });
  }
  async function handle(request, response) {
    if (request.url !== '/desktop-auth/complete') return false;
    response.setHeader('Cache-Control', 'no-store');
    if (request.method !== 'POST' || request.headers.origin !== origin ||
        !request.headers['content-type']?.startsWith('application/json')) {
      response.writeHead(403).end(); return true;
    }
    try {
      let body = '';
      for await (const chunk of request) {
        body += chunk;
        if (body.length > 16384) { response.writeHead(413).end(); return true; }
      }
      const input = JSON.parse(body);
      if (!pending || typeof input.state !== 'string' || input.state.length !== 64 ||
          !timingSafeEqual(Buffer.from(input.state), Buffer.from(pending.state))) {
        response.writeHead(403).end(); return true;
      }
      if (typeof input.idToken !== 'string' || input.idToken.length < 20 || input.idToken.length > 12000) {
        response.writeHead(400).end(); return true;
      }
      const completed = pending;
      pending = undefined;
      clearTimeout(completed.timer);
      // Firebase validates the Google token in the renderer before opening a session.
      completed.resolve(input.idToken);
      response.writeHead(200, { 'Content-Type': 'application/json' }).end('{"ok":true}');
    } catch { response.writeHead(400).end(); }
    return true;
  }
  return { start, handle, cancel };
}
module.exports = { createGoogleAuth };
