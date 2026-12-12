import {initializeApp} from './firebase/firebase-app.js';
import {initializeAuth,indexedDBLocalPersistence,connectAuthEmulator,createUserWithEmailAndPassword,signInWithEmailAndPassword,signOut} from './firebase/firebase-auth.js';
try {
  const params = new URL(location.href);
  const app = initializeApp({projectId:'demo-financial-r241',apiKey:'demo-local-key',appId:'1:123456789000:web:abc123'});
  const auth = initializeAuth(app,{persistence:indexedDBLocalPersistence});
  connectAuthEmulator(auth,'http://127.0.0.1:9099',{disableWarnings:true});
  await auth.authStateReady();
  const email = 'fixture-'+params.searchParams.get('fixture')+'@example.test';
  if(params.searchParams.get('stage')==='recover'){
    if(!auth.currentUser)throw Error('Persistent auth was not restored');
    await signOut(auth);
    if(auth.currentUser)throw Error('Sign-out failed');
  }
  const signIn=params.searchParams.get('stage')==='reserve' ? createUserWithEmailAndPassword : signInWithEmailAndPassword;
  const {user}=await signIn(auth,email,'emulator-only-fixture');
  params.searchParams.set('actor',user.uid);
  history.replaceState(null,'',params);
  console.log('STORE authenticated uid='+user.uid);
  const loader=document.createElement('script');
  loader.src='flutter_bootstrap.js';document.body.appendChild(loader);
} catch(e){console.log('STORE FAIL '+e.message);}
