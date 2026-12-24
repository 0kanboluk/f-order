import { test, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  getDocs,
  collection,
  setDoc,
  updateDoc,
  deleteDoc,
  Timestamp,
  onSnapshot,
  query,
  orderBy,
  limit,
} from 'firebase/firestore';
import { environment, playerToken, fixture, slot, slotId, chat, match, message, user } from './client.mjs';

let env;
let id;
const as = (uid) => env.authenticatedContext(uid, playerToken).firestore();
const seed = (fn) => env.withSecurityRulesDisabled((c) => fn(c.firestore()));
let m;

before(async () => {
  env = await environment();
});

beforeEach(async () => {
  await env.clearFirestore();
  const start = Date.now() + 600000;
  id = slotId(start);
  m = slot(start, ['a'], ['b']);
  await fixture(env, ['a', 'b', 'c', 'admin', 'disabled'], id, m);
  await seed(async (db) => {
    await setDoc(doc(db, 'admins', 'admin'), { enabled: true });
    await setDoc(doc(db, 'admins', 'disabled'), { enabled: false });
  });
});

after(async () => {
  if (env) await env.cleanup();
});

test('regular sends and substitute reads and replies', async () => {
  await assertSucceeds(setDoc(message(as('a'), id, 'one'), chat('a', m.endTime)));
  assert.equal(
    (await assertSucceeds(getDoc(message(as('b'), id, 'one')))).data().text,
    'hello',
  );
  await assertSucceeds(setDoc(message(as('b'), id, 'two'), chat('b', m.endTime)));
});

test('outsider cannot query, read, or send', async () => {
  await setDoc(message(as('a'), id, 'one'), chat('a', m.endTime));
  await assertFails(getDoc(message(as('c'), id, 'one')));
  await assertFails(getDocs(collection(as('c'), 'match_slots', id, 'chatMessages')));
  await assertFails(setDoc(message(as('c'), id, 'two'), chat('c', m.endTime)));
});

test('anonymous denied', async () => {
  await assertFails(
    getDocs(collection(env.unauthenticatedContext().firestore(), 'match_slots', id, 'chatMessages')),
  );
});

test('spoofed identity, blank, oversized, expiry and extra fields denied', async () => {
  const a = as('a');
  for (const payload of [
    chat('b', m.endTime),
    chat('a', m.endTime, '   '),
    chat('a', m.endTime, 'x'.repeat(501)),
    chat('a', Timestamp.now()),
    { ...chat('a', m.endTime), name: 'fake' },
    { ...chat('a', m.endTime), extra: true },
  ]) {
    await assertFails(setDoc(message(a, id, 'bad'), payload));
  }
});

test('live listener receives another participant message', async () => {
  const a = as('a');
  const b = as('b');
  let unsubscribe = () => {};
  let timeout;
  try {
    // Wait for the initial server snapshot so this tests a live change.
    let ready;
    const listening = new Promise(resolve => { ready = resolve; });
    const seen = new Promise((resolve, reject) => {
      timeout = setTimeout(() => reject(Error('No listener update within 10 seconds')), 10000);
      unsubscribe = onSnapshot(
        query(collection(b, 'match_slots', id, 'chatMessages'), orderBy('createdAt', 'desc'), limit(100)),
        (s) => {
          if (!s.metadata.fromCache) ready();
          if (s.docs.some((d) => d.id === 'live')) resolve();
        },
        reject,
      );
    });
    await Promise.race([listening, seen]);
    await Promise.all([seen, setDoc(message(a, id, 'live'), chat('a', m.endTime))]);
  } finally {
    clearTimeout(timeout);
    unsubscribe();
  }
});

test('removed member and inactive profile denied', async () => {
  await setDoc(message(as('a'), id, 'one'), chat('a', m.endTime));
  await seed((db) => updateDoc(match(db, id), { substitutePlayerIds: [] }));
  await assertFails(getDoc(message(as('b'), id, 'one')));
  await seed((db) => updateDoc(user(db, 'a'), { isActive: false }));
  await assertFails(getDoc(message(as('a'), id, 'one')));
});

test('expiry and admin-only cleanup, disabled admin denied', async () => {
  await setDoc(message(as('a'), id, 'one'), chat('a', m.endTime));
  await assertFails(deleteDoc(message(as('admin'), id, 'one')));
  await seed((db) =>
    updateDoc(match(db, id), { endTime: Timestamp.fromMillis(Date.now() - 1000) }),
  );
  await assertFails(getDoc(message(as('a'), id, 'one')));
  await assertFails(setDoc(message(as('a'), id, 'late'), chat('a', m.endTime)));
  await assertFails(deleteDoc(message(as('a'), id, 'one')));
  await assertFails(deleteDoc(message(as('disabled'), id, 'one')));
  await assertSucceeds(deleteDoc(message(as('admin'), id, 'one')));
});
