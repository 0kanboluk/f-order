import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { initializeApp, deleteApp } from 'firebase/app';
import {
  getAuth,
  connectAuthEmulator,
  signInWithCustomToken,
  signOut,

} from 'firebase/auth';
import {
  getFirestore,
  connectFirestoreEmulator,
  doc,
  getDoc,
  getDocs,
  collection,
  collectionGroup,
  query,
  where,
  setDoc,
  updateDoc,
  deleteDoc,
  writeBatch,
  Timestamp,
  serverTimestamp,
} from 'firebase/firestore';
import {
  environment,
  projectId,
  makeProfile,
  user,
  match,
  participant,
  participantBooked,
  report,
  message,
  fixture,
  futureSlot,
  slotId,
  slot,
  book,
  submitReport,
  chat,
} from './client.mjs';

let env;
const as = (id) => env.authenticatedContext(id, {pinSession:true}).firestore();
const anon = () => env.unauthenticatedContext().firestore();
const seed = async (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));

before(async () => {
  env = await environment();
});
beforeEach(async () => env.clearFirestore());
after(async () => {
  if (env) await env.cleanup();
});

const registration = {fullName:'  İpek   Yılmaz ', roomNumber:'304', phoneNumber:'0555 123 4567', password:'012345'};
const login = {fullName:'ipek yılmaz', password:'012345'};
let backend;
before(async () => {
  for (const key of ['FIRESTORE_EMULATOR_HOST','FIREBASE_AUTH_EMULATOR_HOST']) {
    assert.match(process.env[key] || '', /^(localhost|127\.0\.0\.1):[0-9]+$/);
  }
  process.env.GCLOUD_PROJECT = projectId;
  process.env.PIN_PEPPER = 'emulator-only-disposable-key-never-use-live';
  backend = await import('../functions/lib/index.js');
});
const call = (name, data) => backend[name].run({data, rawRequest:{ip:'127.0.0.1'}});

test('I01 real custom-token registration and login with normalized Turkish name and leading zero PIN', async () => {
  if (!process.env.FIREBASE_AUTH_EMULATOR_HOST) throw Error('Start Auth emulator too');
  const app = initializeApp(
    {
      projectId,
      apiKey: 'demo-api-key',
      authDomain: `${projectId}.firebaseapp.com`,
    },
    `auth-${Date.now()}`,
  );
  try {
    const auth = getAuth(app);
    connectAuthEmulator(auth, `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`, {
      disableWarnings: true,
    });
    const db = getFirestore(app);
    const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(':');
    connectFirestoreEmulator(db, host, Number(port));

    const {token} = await call('registerPin', registration);
    const {user:account} = await signInWithCustomToken(auth, token);
    const id = account.uid;
    const profile = (await getDoc(user(db, id))).data();
    assert.equal(profile.fullName, 'İpek Yılmaz');
    assert.equal(profile.phoneNumber, '+905551234567');
    assert.equal(profile.roomNumber, '304');
    assert.ok(!('password' in profile) && !('dormBlock' in profile));
    await signOut(auth);
    await assert.rejects(call('loginPin', {...login, password:'123456'}), {code:'unauthenticated'});
    const result = await call('loginPin', login);
    assert.equal((await signInWithCustomToken(auth, result.token)).user.uid, id);
    await assertSucceeds(getDoc(user(db, id)));
    await assertFails(getDoc(user(env.authenticatedContext(id).firestore(), id)));
    await assertFails(setDoc(user(as('direct'), 'direct'), makeProfile()));
    await assertFails(getDoc(user(anon(), id)));
    await assertFails(getDoc(user(as('other'), id)));
    await assertFails(
      setDoc(user(as('forger'), 'forger'), { ...makeProfile(), noShowCount: 99 }),
    );
    await assertFails(
      setDoc(user(as('bad'), 'bad'), { ...makeProfile(), phoneNumber: 'bad' }),
    );
    await assertFails(updateDoc(user(db, id), { isActive: false }));
    await assertFails(setDoc(doc(db, 'admins', id), { enabled: true }));
  } finally {
    await deleteApp(app);
  }
});

test('I02 calendar: atomic first-booking slot creation, forged timestamp and mismatched ID denied', async () => {
  await fixture(env, ['a']);
  const db = as('a');
  const start = futureSlot();
  const id = slotId(start);

  assert.equal(await book(db, id, 'a', 'book', start), 'regular');
  assert.deepEqual((await getDoc(match(db, id))).data().regularPlayerIds, ['a']);

  // Collection-group query for own active bookings succeeds.
  const myBookings = await assertSucceeds(
    getDocs(
      query(
        collectionGroup(db, 'roster'),
        where('userId', '==', 'a'),
        where('status', '==', 'BOOKED'),
      ),
    ),
  );
  assert.equal(myBookings.docs.length, 1);

  await assertFails(setDoc(match(db, 'slot_fake'), slot(start, ['a'])));
  await assertFails(
    setDoc(match(db, slotId(start + 60000)), slot(start + 60000, ['a'])),
  );
  await assertFails(getDoc(match(anon(), id)));
});

test('I03 booking: 14+2 limit, duplicate and unauthorized mutation, FIFO cancellation, rebook and private roster', async () => {
  const regular = Array.from({ length: 13 }, (_, i) => `p${i}`);
  const start = futureSlot();
  const id = slotId(start);
  await fixture(env, [...regular, 'a', 'b', 'c', 'd', 'outsider'], id, slot(start, regular));

  const a = as('a');
  const b = as('b');
  const c = as('c');
  const d = as('d');

  assert.equal(await book(a, id, 'a'), 'regular');
  assert.equal(await book(b, id, 'b'), 'substitute');
  assert.equal(await book(c, id, 'c'), 'substitute');

  await assert.rejects(book(d, id, 'd'), /full/);
  await assert.rejects(book(a, id, 'a'), /duplicate/);

  await assertFails(
    updateDoc(match(d, id), {
      regularPlayerIds: [...regular, 'a', 'd'],
      updatedAt: serverTimestamp(),
    }),
  );
  await assertFails(
    updateDoc(match(b, id), {
      regularPlayerIds: regular,
      substitutePlayerIds: ['c'],
      updatedAt: serverTimestamp(),
    }),
  );

  // Roster visibility: members can read, outsiders cannot.
  await assertSucceeds(getDoc(participant(a, id, 'b')));
  await assertFails(getDoc(participant(as('outsider'), id, 'a')));
  await assertFails(getDoc(user(a, 'b')));
  await assertFails(deleteDoc(participant(a, id, 'a')));

  // Regular cancels -> first substitute 'b' promoted atomically.
  await book(a, id, 'a', 'cancel');
  const m = (await getDoc(match(b, id))).data();
  assert.deepEqual(m.regularPlayerIds, [...regular, 'b']);
  assert.deepEqual(m.substitutePlayerIds, ['c']);
  assert.equal((await getDoc(participant(b, id, 'b'))).data().playerType, 'REGULAR');

  // Cancelled player 'a' can no longer read other participants' contacts.
  await assertFails(getDoc(participant(a, id, 'b')));

  // Cancelled player 'a' can re-book into the open substitute spot.
  assert.equal(await book(a, id, 'a'), 'substitute');

  // Even a legal-looking booking must atomically write the participant doc.
  await assertFails(
    updateDoc(match(d, id), {
      substitutePlayerIds: ['c', 'd'],
      updatedAt: serverTimestamp(),
    }),
  );
});

test('I04 chat: participants, real sender identity, outsiders, expiry and admin purge', async () => {
  const start = Date.now() + 60000;
  const id = slotId(start);
  const m = slot(start, ['a'], ['b']);
  await fixture(env, ['a', 'b', 'c', 'admin'], id, m);
  await seed((db) => setDoc(doc(db, 'admins', 'admin'), { enabled: true }));

  const a = as('a');
  const b = as('b');
  const c = as('c');
  const admin = as('admin');

  await assertSucceeds(setDoc(message(a, id, 'one'), chat('a', m.endTime)));
  await assertSucceeds(getDoc(message(b, id, 'one')));
  await assertSucceeds(getDocs(collection(b, 'match_slots', id, 'chatMessages')));
  await assertFails(getDoc(message(c, id, 'one')));
  await assertFails(setDoc(message(c, id, 'two'), chat('c', m.endTime)));
  await assertFails(setDoc(message(a, id, 'spoof'), chat('b', m.endTime)));
  await assertFails(setDoc(message(a, id, 'empty'), chat('a', m.endTime, '   ')));
  await assertFails(deleteDoc(message(admin, id, 'one')));

  await seed((db) =>
    updateDoc(match(db, id), { endTime: Timestamp.fromMillis(Date.now() - 1000) }),
  );
  await assertFails(getDoc(message(b, id, 'one')));
  await assertFails(setDoc(message(a, id, 'late'), chat('a', Timestamp.now())));
  await assertSucceeds(deleteDoc(message(admin, id, 'one')));
});

test('I05 reporting: independent reports, atomic fourth report and ban, banned booking, admin revoke and expiry', async () => {
  const regular = ['target', 'a', 'b', 'c', 'd', 'e'];
  const start = Date.now() - 60000;
  const id = slotId(start);
  const futureStart = futureSlot();
  const futureId = slotId(futureStart);

  await fixture(env, [...regular, 'sub', 'outsider', 'admin'], id, slot(start, regular, ['sub']));
  await seed(async (db) => {
    await setDoc(doc(db, 'admins', 'admin'), { enabled: true });
    await setDoc(match(db, futureId), {
      ...slot(futureStart, ['a'], []),
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
  });

  const a = as('a');
  const b = as('b');
  const c = as('c');
  const d = as('d');
  const target = as('target');
  const admin = as('admin');

  await assertFails(
    setDoc(report(a, id, 'a'), {
      matchId: id,
      targetUid: 'a',
      reporterIds: ['a'],
      banApplied: false,
      updatedAt: serverTimestamp(),
    }),
  );
  await assertFails(
    setDoc(report(as('sub'), id, 'target'), {
      matchId: id,
      targetUid: 'target',
      reporterIds: ['sub'],
      banApplied: false,
      updatedAt: serverTimestamp(),
    }),
  );
  await assertFails(
    setDoc(report(as('outsider'), id, 'target'), {
      matchId: id,
      targetUid: 'target',
      reporterIds: ['outsider'],
      banApplied: false,
      updatedAt: serverTimestamp(),
    }),
  );

  await submitReport(a, id, 'a', 'target');
  await submitReport(b, id, 'b', 'target');
  await submitReport(c, id, 'c', 'target');

  await assertFails(
    updateDoc(report(a, id, 'target'), {
      reporterIds: ['a', 'b', 'c', 'a'],
      updatedAt: serverTimestamp(),
    }),
  );
  // Fourth report without atomic ban forbidden.
  await assertFails(
    setDoc(report(d, id, 'target'), {
      matchId: id,
      targetUid: 'target',
      reporterIds: ['a', 'b', 'c', 'd'],
      banApplied: true,
      updatedAt: serverTimestamp(),
    }),
  );
  // Ban without atomic 4th report forbidden.
  await assertFails(
    updateDoc(user(d, 'target'), {
      banUntil: Timestamp.fromMillis(Date.now() + 7 * 86400000),
      banMatch: id,
      noShowCount: 1,
    }),
  );

  await submitReport(d, id, 'd', 'target');
  const p = (await getDoc(user(target, 'target'))).data();
  assert.equal(p.noShowCount, 1);
  assert.ok(p.banUntil instanceof Timestamp);

  // 5th report does not re-ban or increment noShowCount.
  await submitReport(as('e'), id, 'e', 'target');
  assert.equal((await getDoc(user(target, 'target'))).data().noShowCount, 1);

  // Target cannot revoke own ban.
  await assertFails(updateDoc(user(target, 'target'), { banUntil: null, banMatch: null }));

  // Banned user cannot book via transaction or direct writeBatch bypass.
  await assert.rejects(book(target, futureId, 'target'), /banned/);
  const attack = writeBatch(target);
  attack.update(match(target, futureId), {
    regularPlayerIds: ['a', 'target'],
    substitutePlayerIds: [],
    updatedAt: serverTimestamp(),
  });
  attack.set(
    participant(target, futureId, 'target'),
    participantBooked('target', futureId, Timestamp.fromMillis(futureStart), 'REGULAR'),
  );
  await assertFails(attack.commit());

  // Admin can revoke ban.
  await assertSucceeds(updateDoc(user(admin, 'target'), { banUntil: null, banMatch: null }));
  assert.equal(await book(target, futureId, 'target'), 'regular');
  await book(target, futureId, 'target', 'cancel');

  // Expired ban allows booking again.
  await seed((db) =>
    updateDoc(user(db, 'target'), {
      banUntil: Timestamp.fromMillis(Date.now() - 60000),
      banMatch: id,
    }),
  );
  assert.equal(await book(target, futureId, 'target'), 'regular');

  // Admin can deactivate user, blocking reads.
  await assertSucceeds(updateDoc(user(admin, 'target'), { isActive: false }));
  await assertFails(getDoc(match(target, futureId)));
});

test('I06 cancellation and reporting time windows reject direct bypasses', async () => {
  const lateStart = Date.now() + 5 * 60000;
  const lateId = slotId(lateStart);
  await fixture(env, ['a', 'b'], lateId, slot(lateStart, ['a', 'b']));
  const a = as('a');

  const batch = writeBatch(a);
  batch.update(match(a, lateId), {
    regularPlayerIds: ['b'],
    substitutePlayerIds: [],
    updatedAt: serverTimestamp(),
  });
  batch.update(participant(a, lateId, 'a'), {
    status: 'CANCELLED',
    cancelledAt: serverTimestamp(),
  });
  await assertFails(batch.commit());

  const futureStart = futureSlot();
  const futureId = slotId(futureStart);
  await seed((db) =>
    setDoc(match(db, futureId), {
      ...slot(futureStart, ['a', 'b']),
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    }),
  );
  await assertFails(
    setDoc(report(a, futureId, 'b'), {
      matchId: futureId,
      targetUid: 'b',
      reporterIds: ['a'],
      banApplied: false,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('I07 concurrent first booking by the same player commits exactly once', async () => {
  const start = futureSlot(), id = slotId(start);
  await fixture(env, ['a'], id);
  const results = await Promise.allSettled([1, 2].map(() =>
    book(as('a'), id, 'a', 'book', start)));
  assert.deepEqual(results.filter(r => r.status === 'fulfilled').map(r => r.value), ['regular']);
  // Rules can reject the stale write before the SDK retries the transaction.
  const error = results.find(r => r.status === 'rejected').reason;
  assert.ok(error.code === 'permission-denied' || error.message === 'duplicate', error);
  await assert.rejects(book(as('a'), id, 'a'), /duplicate/);
  assert.deepEqual((await getDoc(match(as('a'), id))).data().regularPlayerIds, ['a']);
  assert.equal((await getDoc(participant(as('a'), id, 'a'))).data().status, 'BOOKED');
});

test('I08 simultaneous requests for the final substitute place leave no orphan', async () => {
  const start = futureSlot(), id = slotId(start);
  const players = Array.from({length: 14}, (_, i) => 'p' + i);
  await fixture(env, [...players, 'sub', 'a', 'b'], id, slot(start, players, ['sub']));
  const results = await Promise.allSettled(['a', 'b'].map(uid => book(as(uid), id, uid)));
  assert.deepEqual(results.filter(r => r.status === 'fulfilled').map(r => r.value), ['substitute']);
  // Rules can reject the stale write before the SDK retries the transaction.
  const error = results.find(r => r.status === 'rejected').reason;
  assert.ok(error.code === 'permission-denied' || error.message === 'full', error);
  const loser = results[0].status === 'rejected' ? 'a' : 'b';
  await assert.rejects(book(as(loser), id, loser), /full/);
  const db = as('sub');
  const roster = (await getDoc(match(db, id))).data();
  assert.deepEqual(roster.regularPlayerIds, players);
  assert.equal(roster.substitutePlayerIds.length, 2);
  const winner = roster.substitutePlayerIds[1];
  assert.ok(['a', 'b'].includes(winner));
  for (const uid of ['a', 'b']) {
    assert.equal((await getDoc(participant(db, id, uid))).exists(), uid === winner);
  }
});

test('I09 only admins manage the pitch, closure blocks bookings but permits cancellation', async () => {
  const start = futureSlot(), id = slotId(start);
  await fixture(env, ['a', 'b'], id);
  await seed(db => setDoc(doc(db, 'admins/admin'), {enabled:true}));
  const admin = as('admin'), a = as('a');
  const field = {name:'Pitch', active:false, updatedAt:serverTimestamp()};
  await book(a, id, 'a', 'book', start);
  await assertFails(setDoc(doc(a, 'fields/main'), field));
  await assertFails(setDoc(doc(admin, 'fields/other'), field));
  await assertFails(setDoc(doc(admin, 'fields/main'), {...field, name:''}));
  await setDoc(doc(admin, 'fields/main'), field);
  await assertFails(getDoc(doc(anon(), 'fields/main')));
  assert.equal((await getDoc(doc(a, 'fields/main'))).data().active, false);
  await assertFails(book(as('b'), id, 'b'));
  await assertFails(book(as('b'), slotId(start+3600000), 'b', 'book', start+3600000));
  await book(a, id, 'a', 'cancel');
  await updateDoc(doc(admin, 'fields/main'), {active:true, updatedAt:serverTimestamp()});
  await book(as('b'), id, 'b');
});

test('I10 private notification can only be acknowledged once by its owner', async () => {
  const path = 'users/a/notifications/event';
  const data = {type:'SUBSTITUTE_PROMOTED', createdAt:Timestamp.now(), readAt:null};
  const ref = doc(as('a'), path);
  await assertFails(setDoc(ref, data));
  await seed(db => setDoc(doc(db, path), data));
  await assertFails(getDoc(doc(as('b'), path)));
  await assertSucceeds(getDoc(ref));
  const ack = {readAt:serverTimestamp()};
  await assertFails(updateDoc(doc(as('b'), path), ack));
  await assertFails(updateDoc(ref, {...ack, type:'fake'}));
  await updateDoc(ref, ack);
  await assertFails(updateDoc(ref, ack));
  await assertFails(deleteDoc(ref));
});

test('I11 PIN format, required fields, unknown fields and duplicate registration race', async () => {
  for (const password of [123456,'12345','1234567','abcdef','12 345','１２３４５６','123456\n']) {
    await assert.rejects(call('registerPin', {...registration,password}), {code:'invalid-argument'});
    await assert.rejects(call('loginPin', {...login,password}), {code:'invalid-argument'});
  }
  for (const data of [{...registration,roomNumber:''},{...registration,phoneNumber:'bad'},
      {...registration,dormBlock:'A'},{...registration,fullName:' '}]) {
    await assert.rejects(call('registerPin',data), {code:'invalid-argument'});
  }
  const results = await Promise.allSettled([registration,{...registration,...login}].map(data => call('registerPin',data)));
  assert.equal(results.filter(r => r.status === 'fulfilled').length,1);
  assert.equal(results.find(r => r.status === 'rejected').reason.code,'already-exists');
  for (let i=0;i<6;i++) await assert.rejects(call('loginPin',{...login,password:'999999'}),{code:'unauthenticated'});
  await assert.rejects(call('loginPin',login), {code:'resource-exhausted'});
});

test('I12 roster, messages and old paths cannot expose private contact data', async () => {
  const start = futureSlot(), id = slotId(start);
  await fixture(env,['a','b'],id);
  const a=as('a'), b=as('b');
  await book(a,id,'a','book',start);
  await book(b,id,'b');
  await seed(async db => {
    await setDoc(doc(db,'admins/admin'), {enabled:true});
    for (const path of ['participants/a','messages/old']) {
      await setDoc(doc(db,'match_slots',id,path), {roomNumber:'304',phoneNumber:'+905551234567'});
    }
  });
  const row = (await getDoc(participant(b,id,'a'))).data();
  assert.equal(row.fullName,'Test student');
  for (const field of ['phoneNumber','roomNumber','dormBlock']) assert.ok(!(field in row));
  await assertFails(getDoc(user(b,'a')));
  await assertSucceeds(getDoc(user(as('admin'),'a')));
  for (const path of ['participants/a','messages/old']) await assertFails(getDoc(doc(b,'match_slots',id,path)));
  await assertFails(updateDoc(participant(a,id,'a'), {roomNumber:'304'}));
  await assertFails(setDoc(message(a,id,'bad'), {...chat('a',Timestamp.fromMillis(start+3600000)),room:'304'}));
  for (const path of ['pinAccounts/test','pinAttempts/test']) await assertFails(getDoc(doc(b,path)));
});
