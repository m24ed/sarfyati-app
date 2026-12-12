const { app, BrowserWindow, dialog, shell, Menu, ipcMain } = require('electron');
const path = require('node:path');
const fs = require('node:fs');
const { createStaticServer } = require('./static-server.cjs');
const { createGoogleAuth } = require('./google-auth.cjs');
const port = process.argv.includes('--sarfiyat-smoke-test') ? 47832 : 47831;
const origin = `http://localhost:${port}`;
let server;
let window;
const googleAuth = createGoogleAuth({ openExternal: url => shell.openExternal(url), origin });

if (process.argv.includes('--sarfiyat-smoke-test')) {
  const profile = path.join(app.getPath('temp'), 'sarfiyat-desktop-smoke-profile');
  fs.mkdirSync(profile, { recursive: true });
  app.setPath('userData', profile);
}

if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on('second-instance', () => {
    if (window?.isMinimized()) window.restore();
    window?.focus();
  });
  app.whenReady().then(async () => {
    // One stable origin keeps Firebase sessions and IndexedDB across restarts.
    server = createStaticServer(path.join(__dirname, 'web'), port, googleAuth.handle);
    try {
      await new Promise((resolve, reject) => {
        server.once('error', reject);
        server.listen(port, '127.0.0.1', resolve);
      });
    } catch {
      dialog.showErrorBox('Sarfiyati', 'تعذر تشغيل البرنامج. المنفذ المحلي 47831 مستخدم؛ أغلق النسخة الأخرى وأعد المحاولة.');
      app.quit(); return;
    }
    Menu.setApplicationMenu(null);
    window = new BrowserWindow({
      title: 'sarfiyati', width: 1180, height: 850, minWidth: 420, minHeight: 620,
      backgroundColor: '#09121a', icon: path.join(__dirname, 'icon.png'),
      show: false,
      webPreferences: { nodeIntegration: false, contextIsolation: true, sandbox: true,
        preload: path.join(__dirname, 'preload.cjs') },
    });
    window.once('ready-to-show', () => {
      if (!process.argv.includes('--sarfiyat-smoke-test')) window.show();
    });
    window.webContents.on('will-navigate', (event, url) => {
      if (new URL(url).origin !== origin) event.preventDefault();
    });
    window.webContents.setWindowOpenHandler(({ url }) => {
      // External links are opened by the OS, never as privileged app windows.
      if (url.startsWith('https://')) shell.openExternal(url);
      return { action: 'deny' };
    });
    window.webContents.session.setPermissionRequestHandler((_contents, _permission, callback) => callback(false));
    window.webContents.session.on('will-download', (_event, item) => {
      item.setSaveDialogOptions({ title: 'حفظ الملف', defaultPath: item.getFilename() });
    });
    function verifySender(event) {
      if (event.sender !== window.webContents ||
          event.senderFrame !== window.webContents.mainFrame ||
          new URL(event.senderFrame.url).origin !== origin) throw new Error('Unauthorized login request');
    }
    ipcMain.handle('sarfiyat:google-sign-in', async event => {
      verifySender(event);
      const token = await googleAuth.start();
      if (!process.argv.includes('--sarfiyat-smoke-test')) {
        if (window.isMinimized()) window.restore();
        window.show(); window.focus();
      }
      return token;
    });
    ipcMain.handle('sarfiyat:google-cancel', event => { verifySender(event); googleAuth.cancel(); });
    await window.loadURL(origin);
  }).catch(error => {
    dialog.showErrorBox('Sarfiyati', error.message);
    app.quit();
  });
}
app.on('window-all-closed', () => app.quit());
app.on('before-quit', () => { googleAuth.cancel(); server?.close(); });
