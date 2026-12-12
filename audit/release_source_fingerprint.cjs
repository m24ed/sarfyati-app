// Run from the repository root. Hash relative paths and file bytes, including
// the packaged desktop SDK. Toolchains and signing keys are separate inputs.
const fs = require('node:fs');
const path = require('node:path');
const { createHash } = require('node:crypto');
const inputs = [
  'lib', 'web', 'assets', 'pubspec.yaml', 'pubspec.lock', 'android/app/src',
  'android/app/google-services.json', 'android/app/build.gradle.kts',
  'android/gradle', 'android/build.gradle.kts', 'android/settings.gradle.kts',
  'android/gradle.properties', 'desktop/web/firebase', 'desktop/web/firebase-local.js',
  'desktop/package.json', 'desktop/pnpm-lock.yaml', 'desktop/main.cjs',
  'desktop/static-server.cjs', 'desktop/google-auth.cjs', 'desktop/preload.cjs',
  'desktop/browser-login.html', 'desktop/browser-login.js', 'desktop/icon.png',
];
function files(input) {
  if (!fs.statSync(input).isDirectory()) return [input];
  return fs.readdirSync(input).flatMap(name => files(path.posix.join(input, name)));
}
const hash = createHash('sha256');
const names = inputs.flatMap(files).sort();
for (const name of names) {
  const digest = createHash('sha256').update(fs.readFileSync(name)).digest('hex');
  hash.update(name + '\0' + digest + '\n');
}
console.log(JSON.stringify({ files: names.length, sha256: hash.digest('hex') }));
