import assert from 'node:assert/strict';
import {initializeApp,deleteApp} from 'firebase/app';
import {getAuth,connectAuthEmulator,signInWithCustomToken,signOut} from 'firebase/auth';
import {getFunctions,connectFunctionsEmulator,httpsCallable} from 'firebase/functions';

const projectId = 'demo-forder-spark';
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST,'127.0.0.1:19099');
assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:18080');
const app = initializeApp({projectId,apiKey:'demo-key'});
const auth=getAuth(app);
connectAuthEmulator(auth,'http://127.0.0.1:19099');
const fns=getFunctions(app,'europe-west3');
connectFunctionsEmulator(fns,'127.0.0.1',15001);
const register=httpsCallable(fns,'registerPin');
const login=httpsCallable(fns,'loginPin');
const credentials={fullName:'Merve Çelik',password:'001234'};
try {
  const payload={...credentials,roomNumber:'10',phoneNumber:'05551234567'};
  const result=await register(payload);
  const {user}=await signInWithCustomToken(auth,result.data.token);
  assert.equal((await user.getIdTokenResult()).claims.pinSession,true);
  await signOut(auth);
  await assert.rejects(register(payload),{code:'functions/already-exists'});
  await assert.rejects(login({...credentials,password:'abcdef'}),{code:'functions/invalid-argument'});
  const session=await login({...credentials,fullName:'  MERVE   ÇELİK  '});
  const second=await signInWithCustomToken(auth,session.data.token);
  assert.equal(second.user.uid,user.uid);
  console.log('PIN callable HTTP registration, duplicate rejection, validation and login passed');
} finally {
  await deleteApp(app);
}
