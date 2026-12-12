import { initializeApp } from './firebase/firebase-app.js';
import { getAuth, GoogleAuthProvider, signInWithPopup, setPersistence, inMemoryPersistence, signOut } from './firebase/firebase-auth.js';

const state = location.hash.slice(1);
history.replaceState(null, '', location.pathname);
const button = document.getElementById('login');
const status = document.getElementById('status');
const auth = getAuth(initializeApp({
  apiKey: 'AIzaSyA5J_HiiPPiW_962ca61-mf_H5RJzK46OE',
  appId: '1:530797262601:web:f90209fed2afc6288bc5d8',
  authDomain: 'sarfiyat-app.firebaseapp.com', projectId: 'sarfiyat-app',
}));
await setPersistence(auth, inMemoryPersistence);
const provider = new GoogleAuthProvider();
provider.setCustomParameters({ prompt: 'select_account' });

async function login() {
  if (!/^[a-f0-9]{64}$/.test(state)) {
    status.textContent = 'افتح تسجيل الدخول من زر Google داخل برنامج صرفياتي.';
    button.disabled = true; return;
  }
  button.disabled = true;
  try {
    status.textContent = 'اختر حسابك في نافذة Google…';
    const result = await signInWithPopup(auth, provider);
    const credential = GoogleAuthProvider.credentialFromResult(result);
    if (!credential?.idToken) throw new Error('Missing Google credential');
    const response = await fetch('/desktop-auth/complete', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ state, idToken: credential.idToken }),
    });
    if (!response.ok) throw new Error('Desktop request expired');
    await signOut(auth);
    status.textContent = 'تم اختيار الحساب. ارجع إلى برنامج صرفياتي لإكمال الدخول؛ يمكنك إغلاق هذه الصفحة.';
    button.hidden = true;
  } catch (error) {
    await signOut(auth).catch(() => {});
    status.textContent = error.code === 'auth/popup-blocked'
      ? 'اضغط «اختيار حساب Google» للسماح للمتصفح بفتح نافذة الحسابات.'
      : error.code === 'auth/popup-closed-by-user'
        ? 'أُغلقت نافذة Google. يمكنك اختيار الحساب مجددًا.'
        : 'لم يكتمل الدخول. أعد المحاولة من البرنامج وتأكد من اتصال الإنترنت.';
    button.disabled = false;
  }
}
button.addEventListener('click', login);
// Browsers which permit the popup show the account chooser immediately.
await login();
