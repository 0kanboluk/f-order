const test = require('node:test');
const assert = require('node:assert/strict');

test('promotion persists without tokens and redelivery preserves acknowledgement', async () => {
  assert.match(process.env.FIRESTORE_EMULATOR_HOST || '', /^(localhost|127\.0\.0\.1):\d+$/);
  process.env.GCLOUD_PROJECT = 'demo-forder-spark';
  const {notifyPromotedSubstitute} = require('./lib/index.js');
  const {getFirestore, Timestamp} = require('firebase-admin/firestore');
  const db = getFirestore();
  const id = 'promotion-' + Date.now();
  const ref = db.doc('users/promoted/notifications/' + id);
  const event = {
    id, params: {userId:'promoted', matchId:'test-match'},
    data: {
      before: {data: () => ({status:'BOOKED', playerType:'SUBSTITUTE'})},
      after: {data: () => ({status:'BOOKED', playerType:'REGULAR', matchStartTime:Timestamp.now()})},
    },
  };
  try {
    await notifyPromotedSubstitute.run(event);
    const item = (await ref.get()).data();
    assert.equal(item.type, 'SUBSTITUTE_PROMOTED');
    assert.equal(item.readAt, null);
    await ref.update({readAt:Timestamp.now()});
    await notifyPromotedSubstitute.run(event);
    assert.ok((await ref.get()).data().readAt);
  } finally {
    await db.terminate();
  }
});
