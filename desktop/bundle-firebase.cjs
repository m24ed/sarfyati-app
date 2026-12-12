const fs = require('node:fs/promises');
const path = require('node:path');
const { fileURLToPath } = require('node:url');

async function bundleFirebase() {
  const configuration = JSON.parse(await fs.readFile(path.join(__dirname, '../.dart_tool/package_config.json'), 'utf8'));
  const entry = configuration.packages.find(item => item.name === 'firebase_core_web');
  const packageRoot = fileURLToPath(new URL(entry.rootUri, new URL('../.dart_tool/package_config.json', `file:///${__dirname.replaceAll('\\', '/')}/`)));
  const source = await fs.readFile(path.join(packageRoot, 'lib/src/firebase_sdk_version.dart'), 'utf8');
  const version = source.match(/supportedFirebaseJsSdkVersion\s*=\s*'([^']+)'/)[1];
  const base = `https://www.gstatic.com/firebasejs/${version}/`;
  const destination = path.join(__dirname, 'web/firebase');
  await fs.mkdir(destination, { recursive: true });
  for (const name of ['app', 'auth', 'firestore']) {
    const response = await fetch(`${base}firebase-${name}.js`);
    if (!response.ok) throw new Error(`Firebase ${name}: HTTP ${response.status}`);
    const script = (await response.text()).replaceAll(base, './');
    await fs.writeFile(path.join(destination, `firebase-${name}.js`), script);
  }
  await fs.writeFile(path.join(__dirname, 'web/firebase-local.js'), `
import * as core from './firebase/firebase-app.js';
import * as auth from './firebase/firebase-auth.js';
import * as firestore from './firebase/firebase-firestore.js';
window.firebase_core = core;
window.firebase_auth = auth;
window.firebase_firestore = firestore;
const loader = document.createElement('script');
loader.src = 'flutter_bootstrap.js';
document.body.appendChild(loader);
`);
  const index = path.join(__dirname, 'web/index.html');
  const html = await fs.readFile(index, 'utf8');
  await fs.writeFile(index, html.replace('<script src="flutter_bootstrap.js" async></script>', '<script type="module" src="firebase-local.js"></script>'));
  console.log(`Bundled Firebase ${version} locally`);
}
if (require.main === module) bundleFirebase().catch(error => { console.error(error); process.exitCode = 1; });
module.exports = { bundleFirebase };
