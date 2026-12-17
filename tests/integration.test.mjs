import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { initializeApp, deleteApp } from 'firebase/app';
import {
  getAuth,
  connectAuthEmulator,
  createUserWithEmailAndPassword,
  signOut,
  signInWithEmailAndPassword,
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
const as = (id) => env.authenticatedContext(id).firestore();
const anon = () => env.unauthenticatedContext().firestore();
const seed = async (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));

before(async () => {
  env = await environment();
});
beforeEach(async () => env.clearFirestore());
after(async () => {
  if (env) await env.cleanup();
});

test('I01 real Auth emulator registration/login, owner profile, anonymous and forged registration denied', async () => {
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

    const email = `student-${Date.now()}@example.com`;
    const password = 'demo-pass-123';
    const cred = await createUserWithEmailAndPassword(auth, email, password);
    const id = cred.user.uid;

    await assertSucceeds(setDoc(user(db, id), makeProfile()));
    await signOut(auth);
    await assert.rejects(signInWithEmailAndPassword(auth, email, 'wrong-password'));
    await signInWithEmailAndPassword(auth, email, password);
    assert.equal((await getDoc(user(db, id))).data().roomNumber, '304');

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
        collectionGroup(db, 'participants'),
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
  await assertSucceeds(getDocs(collection(b, 'match_slots', id, 'messages')));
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
