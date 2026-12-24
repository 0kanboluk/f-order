// TEST CLIENT ONLY. No Node process is used by the deployed mobile application.
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import {
  doc,
  setDoc,
  runTransaction,
  serverTimestamp,
  increment,
  Timestamp,
} from 'firebase/firestore';

export const projectId = 'demo-forder-spark';

export function emulatorOnly() {
  if (!process.env.FIRESTORE_EMULATOR_HOST) {
    throw Error(
      'Run with firebase emulators:exec --project demo-forder-spark. Production testing is disabled.',
    );
  }
}

export async function environment() {
  emulatorOnly();
  return initializeTestEnvironment({
    projectId,
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
}

export const playerToken = {
  firebase: {sign_in_provider: 'password'},
  email: 'a'.repeat(64) + '@pin.forder.invalid',
};

export const contact = {
  fullName: 'Test student',
  phoneNumber: '+905551234567',
  dormBlock: 'A',
  roomNumber: '304',
};

export const makeProfile = () => ({
  ...contact,
  isActive: true,
  banUntil: null,
  banMatch: null,
  noShowCount: 0,
  createdAt: serverTimestamp(),
});

export const user = (db, id) => doc(db, 'users', id);
export const match = (db, id) => doc(db, 'match_slots', id);
export const participant = (db, id, uid) =>
  doc(db, 'match_slots', id, 'roster', uid);
export const report = (db, id, target) =>
  doc(db, 'match_slots', id, 'reports', target);
export const message = (db, id, msg) =>
  doc(db, 'match_slots', id, 'chatMessages', msg);

export const slotId = (startMillis) => `slot_${startMillis}`;

export function futureSlot() {
  const now = new Date();
  return Date.UTC(
    now.getUTCFullYear(),
    now.getUTCMonth(),
    now.getUTCDate() + 1,
    13,
  );
}

export function slot(startMillis, regularPlayerIds = [], substitutePlayerIds = []) {
  const id = slotId(startMillis);
  return {
    matchId: id,
    startTime: Timestamp.fromMillis(startMillis),
    endTime: Timestamp.fromMillis(startMillis + 3600000),
    regularCapacity: 14,
    substituteCapacity: 2,
    regularPlayerIds,
    substitutePlayerIds,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

export function participantBooked(uid, matchId, startTime, playerType) {
  return {
    userId: uid,
    matchId,
    matchStartTime: startTime,
    playerType,
    status: 'BOOKED',
    fullName: contact.fullName,
    bookedAt: serverTimestamp(),
    cancelledAt: null,
    promotedAt: null,
  };
}

export async function fixture(env, ids, matchId, matchData) {
  await env.withSecurityRulesDisabled(async (c) => {
    const db = c.firestore();
    await Promise.all(
      ids.map((id) =>
        setDoc(user(db, id), {
          ...contact,
          isActive: true,
          banUntil: null,
          banMatch: null,
          noShowCount: 0,
          createdAt: Timestamp.now(),
        }),
      ),
    );
    if (matchData) {
      await setDoc(match(db, matchId), {
        ...matchData,
        matchId,
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      });
      await Promise.all([
        ...matchData.regularPlayerIds.map((uid) =>
          setDoc(
            participant(db, matchId, uid),
            {
              ...participantBooked(uid, matchId, matchData.startTime, 'REGULAR'),
              bookedAt: Timestamp.now(),
            },
          ),
        ),
        ...matchData.substitutePlayerIds.map((uid) =>
          setDoc(
            participant(db, matchId, uid),
            {
              ...participantBooked(uid, matchId, matchData.startTime, 'SUBSTITUTE'),
              bookedAt: Timestamp.now(),
            },
          ),
        ),
      ]);
    }
  });
}

export async function book(db, id, uid, action = 'book', startMillis = null) {
  return runTransaction(
    db,
    async (tx) => {
      const pSnap = await tx.get(user(db, uid));
      const p = pSnap.data();
      if (!p || !p.isActive) throw Error('inactive');
      const mSnap = await tx.get(match(db, id));

      if (action === 'book') {
        if (p.banUntil && p.banUntil.toMillis() > Date.now()) {
          throw Error('banned');
        }
        if (!mSnap.exists()) {
          if (startMillis == null) throw Error('missing startMillis');
          const m = slot(startMillis, [uid], []);
          tx.set(match(db, id), m);
          tx.set(
            participant(db, id, uid),
            participantBooked(uid, id, m.startTime, 'REGULAR'),
          );
          return 'regular';
        }
        const m = mSnap.data();
        const regular = [...m.regularPlayerIds];
        const subs = [...m.substitutePlayerIds];
        if (regular.includes(uid) || subs.includes(uid)) {
          throw Error('duplicate');
        }
        if (Date.now() >= m.startTime.toMillis()) throw Error('started');
        let playerType;
        if (regular.length < 14) {
          regular.push(uid);
          playerType = 'REGULAR';
        } else if (subs.length < 2) {
          subs.push(uid);
          playerType = 'SUBSTITUTE';
        } else {
          throw Error('full');
        }
        tx.update(match(db, id), {
          regularPlayerIds: regular,
          substitutePlayerIds: subs,
          updatedAt: serverTimestamp(),
        });
        tx.set(
          participant(db, id, uid),
          participantBooked(uid, id, m.startTime, playerType),
        );
        return playerType === 'REGULAR' ? 'regular' : 'substitute';
      } else {
        const m = mSnap.data();
        if (!m) throw Error('unbooked');
        if (Date.now() >= m.startTime.toMillis() - 600000) throw Error('late');
        const regular = [...m.regularPlayerIds];
        const subs = [...m.substitutePlayerIds];
        let promoted = null;
        if (regular.includes(uid)) {
          regular.splice(regular.indexOf(uid), 1);
          if (subs.length) {
            promoted = subs.shift();
            regular.push(promoted);
          }
        } else if (subs.includes(uid)) {
          subs.splice(subs.indexOf(uid), 1);
        } else {
          throw Error('unbooked');
        }
        tx.update(match(db, id), {
          regularPlayerIds: regular,
          substitutePlayerIds: subs,
          updatedAt: serverTimestamp(),
        });
        tx.update(participant(db, id, uid), {
          status: 'CANCELLED',
          cancelledAt: serverTimestamp(),
        });
        if (promoted) {
          tx.update(participant(db, id, promoted), {
            playerType: 'REGULAR',
            promotedAt: serverTimestamp(),
          });
        }
        return 'cancelled';
      }
    },
    { maxAttempts: 5 },
  );
}

export async function submitReport(db, id, uid, target) {
  return runTransaction(db, async (tx) => {
    const m = (await tx.get(match(db, id))).data();
    const ref = report(db, id, target);
    const old = await tx.get(ref);
    const reporterIds = old.exists() ? [...old.data().reporterIds] : [];
    const alreadyApplied = old.exists() && old.data().banApplied === true;
    if (
      uid === target ||
      !m.regularPlayerIds.includes(uid) ||
      !m.regularPlayerIds.includes(target) ||
      reporterIds.includes(uid)
    ) {
      throw Error('invalid report');
    }
    reporterIds.push(uid);
    const shouldApplyBan = !alreadyApplied && reporterIds.length >= 4;
    tx.set(ref, {
      matchId: id,
      targetUid: target,
      reporterIds,
      banApplied: alreadyApplied || shouldApplyBan,
      updatedAt: serverTimestamp(),
    });
    if (shouldApplyBan) {
      const banUntil = Timestamp.fromMillis(Date.now() + 7 * 86400000);
      tx.update(user(db, target), {
        banUntil,
        banMatch: id,
        noShowCount: increment(1),
      });
    }
  });
}

export const chat = (uid, end, text = 'hello') => ({
  uid,
  name: contact.fullName,
  text,
  createdAt: serverTimestamp(),
  expiresAt: end,
});
