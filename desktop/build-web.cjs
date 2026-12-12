const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const flutter = process.env.FLUTTER_BIN || 'C:\\flutter\\bin\\flutter.bat';
function run(args) {
  const result = spawnSync(flutter, args, { cwd: root, stdio: 'inherit', shell: process.platform === 'win32' });
  if (result.status !== 0) process.exit(result.status || 1);
}
run(['pub', 'get']);
run(['pub', 'run', 'sqflite_common_ffi_web:setup']);
run(['build', 'web', '--release', '--no-web-resources-cdn', '--dart-define=SARFIYAT_DESKTOP=true']);
fs.cpSync(path.join(root, 'build/web'), path.join(__dirname, 'web'), { recursive: true });
fs.copyFileSync(path.join(root, 'assets/images/app_icon.png'), path.join(__dirname, 'icon.png'));
for (const file of ['browser-login.html', 'browser-login.js']) {
  fs.copyFileSync(path.join(__dirname, file), path.join(__dirname, 'web', file));
}
require('./bundle-firebase.cjs').bundleFirebase().catch(error => { console.error(error); process.exitCode = 1; });
