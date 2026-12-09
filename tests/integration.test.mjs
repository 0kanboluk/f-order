import {test,before,after,beforeEach} from 'node:test';
import assert from 'node:assert/strict';
import {assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {initializeApp,deleteApp} from 'firebase/app';
import {getAuth,connectAuthEmulator,createUserWithEmailAndPassword,signOut,signInWithEmailAndPassword} from 'firebase/auth';
import {getFirestore,connectFirestoreEmulator,doc,getDoc,getDocs,collection,setDoc,updateDoc,deleteDoc,writeBatch,Timestamp,serverTimestamp} from 'firebase/firestore';
import {environment,projectId,profile,contact,user,match,roster,report,message,fixture,futureSlot,slot,book,submitReport,chat} from './client.mjs';
let env;
const as=id=>env.authenticatedContext(id).firestore();
const anon=()=>env.unauthenticatedContext().firestore();
const seed=async(fn)=>env.withSecurityRulesDisabled(c=>fn(c.firestore()));
before(async()=>{env=await environment();});
beforeEach(async()=>env.clearFirestore());
after(async()=>{if(env)await env.cleanup();});

test('I01 real Auth emulator registration/login, owner profile, anonymous and forged registration denied',async()=>{
  if(!process.env.FIREBASE_AUTH_EMULATOR_HOST)throw Error('Start Auth emulator too');
  const app=initializeApp({projectId,apiKey:'demo-api-key',authDomain:`${projectId}.firebaseapp.com`},`auth-${Date.now()}`);
  try{
    const auth=getAuth(app);connectAuthEmulator(auth,`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`,{disableWarnings:true});
    const db=getFirestore(app);const [host,port]=process.env.FIRESTORE_EMULATOR_HOST.split(':');connectFirestoreEmulator(db,host,Number(port));
    const email=`student-${Date.now()}@example.com`,password='demo-pass-123';
    const cred=await createUserWithEmailAndPassword(auth,email,password);const id=cred.user.uid;
    await assertSucceeds(setDoc(user(db,id),profile));await signOut(auth);
    await assert.rejects(signInWithEmailAndPassword(auth,email,'wrong-password'));
    await signInWithEmailAndPassword(auth,email,password);
    assert.equal((await getDoc(user(db,id))).data().room,'304');
    await assertFails(getDoc(user(anon(),id)));await assertFails(getDoc(user(as('other'),id)));
    await assertFails(setDoc(user(as('forger'),'forger'),{...profile,noShowCount:99}));
    await assertFails(setDoc(user(as('bad'),'bad'),{...profile,phone:'bad'}));
    await assertFails(updateDoc(user(db,id),{active:false}));
    await assertFails(setDoc(doc(db,'admins',id),{enabled:true}));
  }finally{await deleteApp(app);}
});
test('I02 calendar: deterministic hourly slot creation, read, forged timestamp and duplicate overwrite denied',async()=>{
  await fixture(env,['a']);const db=as('a'),start=futureSlot(),id=String(start),m=slot(start);
  await assertSucceeds(setDoc(match(db,id),m));
  assert.equal((await getDoc(match(db,id))).data().regular.length,0);
  await assertFails(setDoc(match(db,'fake'),m));
  await assertFails(setDoc(match(db,String(start+60000)),slot(start+60000)));
  await assertFails(setDoc(match(db,id),{...m,regular:['fake']}));
  await assertFails(getDoc(match(anon(),id)));
});
test('I03 booking: 14+2 limit, duplicate and unauthorized mutation, FIFO cancellation and private roster',async()=>{
  const regular=Array.from({length:13},(_,i)=>`p${i}`),start=futureSlot(),id=String(start);
  await fixture(env,[...regular,'a','b','c','d','outsider'],id,slot(start,regular));
  const a=as('a'),b=as('b'),c=as('c'),d=as('d');
  assert.equal(await book(a,id,'a'),'regular');assert.equal(await book(b,id,'b'),'substitute');assert.equal(await book(c,id,'c'),'substitute');
  await assert.rejects(book(d,id,'d'),/full/);await assert.rejects(book(a,id,'a'),/duplicate/);
  await assertFails(updateDoc(match(d,id),{regular:[...regular,'a','d']}));
  await assertFails(updateDoc(match(b,id),{regular:regular,subs:['c']}));
  await assertSucceeds(getDoc(roster(a,id,'b')));await assertFails(getDoc(roster(as('outsider'),id,'a')));
  await assertFails(getDoc(user(a,'b')));await assertFails(deleteDoc(roster(a,id,'a')));
  await book(a,id,'a','cancel');const m=(await getDoc(match(b,id))).data();
  assert.deepEqual(m.regular,[...regular,'b']);assert.deepEqual(m.subs,['c']);
  await assertFails(getDoc(roster(a,id,'b')));
  // Even a legal-looking booking must atomically create the matching contact copy.
  await assertFails(updateDoc(match(d,id),{subs:['c','d']}));
});
test('I04 chat: participants, real sender identity, outsiders, expiry and admin purge',async()=>{
  const id='chat-fixture',start=Date.now()+60000,m=slot(start,['a'],['b']);
  await fixture(env,['a','b','c','admin'],id,m);await seed(db=>setDoc(doc(db,'admins','admin'),{enabled:true}));
  const a=as('a'),b=as('b'),c=as('c'),admin=as('admin');
  await assertSucceeds(setDoc(message(a,id,'one'),chat('a',m.end)));
  await assertSucceeds(getDoc(message(b,id,'one')));
  await assertSucceeds(getDocs(collection(b,'matches',id,'messages')));
  await assertFails(getDoc(message(c,id,'one')));
  await assertFails(setDoc(message(c,id,'two'),chat('c',m.end)));
  await assertFails(setDoc(message(a,id,'spoof'),chat('b',m.end)));
  await assertFails(setDoc(message(a,id,'empty'),chat('a',m.end,'   ')));
  await assertFails(deleteDoc(message(admin,id,'one')));
  await seed(db=>updateDoc(match(db,id),{end:Timestamp.fromMillis(Date.now()-1000)}));
  await assertFails(getDoc(message(b,id,'one')));
  await assertFails(setDoc(message(a,id,'late'),chat('a',Timestamp.now())));
  await assertSucceeds(deleteDoc(message(admin,id,'one')));
});
test('I05 reporting: independent reports, atomic fourth report and ban, banned booking, admin revoke and expiry',async()=>{
  const regular=['target','a','b','c','d','e'],id='active-fixture',start=Date.now()-60000;
  await fixture(env,[...regular,'sub','outsider','admin'],id,slot(start,regular,['sub']));
  await seed(async db=>{await setDoc(doc(db,'admins','admin'),{enabled:true});await setDoc(match(db,String(futureSlot())),slot(futureSlot()));});
  const a=as('a'),b=as('b'),c=as('c'),d=as('d'),target=as('target'),admin=as('admin');
  await assertFails(setDoc(report(a,id,'a'),{reporters:['a']}));
  await assertFails(setDoc(report(as('sub'),id,'target'),{reporters:['sub']}));
  await assertFails(setDoc(report(as('outsider'),id,'target'),{reporters:['outsider']}));
  await submitReport(a,id,'a','target');await submitReport(b,id,'b','target');await submitReport(c,id,'c','target');
  await assertFails(updateDoc(report(a,id,'target'),{reporters:['a','b','c','a']}));
  await assertFails(updateDoc(report(d,id,'target'),{reporters:['a','b','c','d']})); // Fourth without ban forbidden.
  await assertFails(updateDoc(user(d,'target'),{bannedAt:serverTimestamp(),banMatch:id,noShowCount:1})); // Ban without report forbidden.
  await submitReport(d,id,'d','target');
  const p=(await getDoc(user(target,'target'))).data();assert.equal(p.noShowCount,1);assert.ok(p.bannedAt instanceof Timestamp);
  await submitReport(as('e'),id,'e','target');assert.equal((await getDoc(user(target,'target'))).data().noShowCount,1);
  await assertFails(updateDoc(user(target,'target'),{bannedAt:null,banMatch:null}));
  const future=String(futureSlot());await assert.rejects(book(target,future,'target'),/banned/);
  const attack=writeBatch(target);attack.update(match(target,future),{regular:['target']});attack.set(roster(target,future,'target'),contact);await assertFails(attack.commit());
  await assertSucceeds(updateDoc(user(admin,'target'),{bannedAt:null,banMatch:null}));
  assert.equal(await book(target,future,'target'),'regular');await book(target,future,'target','cancel');
  await seed(db=>updateDoc(user(db,'target'),{bannedAt:Timestamp.fromMillis(Date.now()-8*86400000),banMatch:id}));
  assert.equal(await book(target,future,'target'),'regular');
  await assertSucceeds(updateDoc(user(admin,'target'),{active:false}));
  await assertFails(getDoc(match(target,future)));
});
test('I06 cancellation and reporting time windows reject direct bypasses',async()=>{
  const id='late',m=slot(Date.now()+5*60000,['a','b']);await fixture(env,['a','b'],id,m);const a=as('a');
  const batch=writeBatch(a);batch.update(match(a,id),{regular:['b']});batch.delete(roster(a,id,'a'));await assertFails(batch.commit());
  const future=String(futureSlot());await seed(db=>setDoc(match(db,future),slot(futureSlot(),['a','b'])));
  await assertFails(setDoc(report(a,future,'b'),{reporters:['a']}));
});
