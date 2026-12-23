import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forder/features/booking/data/firestore_mappers.dart';
import 'package:forder/features/booking/data/match_repository.dart';
import 'package:forder/features/booking/domain/booking_enums.dart';
import 'package:forder/features/booking/domain/booking_exceptions.dart';
import 'package:forder/features/booking/domain/match_slot.dart';

void main() {
  final kickoff = DateTime.utc(2026, 12, 10, 15, 0); // 18:00 pitch-local
  final now = kickoff.subtract(const Duration(hours: 2));

  late FakeFirebaseFirestore db;
  late MatchRepository repo;

  Future<void> seedUser(
    String uid, {
    bool isActive = true,
    DateTime? banUntil,
  }) async {
    await db.collection(FsPaths.users).doc(uid).set({
      'fullName': 'Player $uid',
      'phoneNumber': '+90555000$uid',
      'roomNumber': '101',
      'isActive': isActive,
      if (banUntil != null) 'banUntil': Timestamp.fromDate(banUntil),
    });
  }

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = MatchRepository(db, clock: () => now);
  });

  test('first booking creates slot and participant documents atomically',
      () async {
    await seedUser('u1');
    final outcome = await repo.book(uid: 'u1', startTime: kickoff);

    expect(outcome.playerType, PlayerType.regular);
    expect(outcome.slot.regularPlayerIds, ['u1']);

    final matchId = MatchSlot.matchIdFor(kickoff);
    final slotSnap = await db.collection(FsPaths.matchSlots).doc(matchId).get();
    expect(slotSnap.exists, isTrue);

    final partSnap = await db
        .collection(FsPaths.matchSlots)
        .doc(matchId)
        .collection(FsPaths.roster)
        .doc('u1')
        .get();
    expect(partSnap.exists, isTrue);
    expect(partSnap.reference.parent.id, 'roster');
    for (final key in ['phoneNumber', 'roomNumber', 'dormBlock']) {
      expect(partSnap.data()!.containsKey(key), isFalse);
    }
    expect(partSnap.data()?[ParticipantFields.playerType], 'REGULAR');
    expect(partSnap.data()?[ParticipantFields.status], 'BOOKED');
  });

  test('banned user is rejected inside transaction', () async {
    await seedUser('banned', banUntil: now.add(const Duration(days: 5)));
    expect(
      () => repo.book(uid: 'banned', startTime: kickoff),
      throwsA(isA<UserBannedException>()),
    );
  });

  test('14 regulars + 2 subs fill slot, regular cancel promotes sub #1 (FIFO)',
      () async {
    for (var i = 1; i <= 16; i++) {
      await seedUser('p$i');
    }
    await seedUser('p17');

    for (var i = 1; i <= 14; i++) {
      final res = await repo.book(uid: 'p$i', startTime: kickoff);
      expect(res.playerType, PlayerType.regular);
    }
    final sub1 = await repo.book(uid: 'p15', startTime: kickoff);
    expect(sub1.playerType, PlayerType.substitute);
    final sub2 = await repo.book(uid: 'p16', startTime: kickoff);
    expect(sub2.playerType, PlayerType.substitute);

    await expectLater(
      repo.book(uid: 'p17', startTime: kickoff),
      throwsA(isA<MatchFullException>()),
    );

    final matchId = MatchSlot.matchIdFor(kickoff);
    final cancelRes = await repo.cancel(uid: 'p2', matchId: matchId);

    expect(cancelRes.promotedUid, 'p15');
    expect(cancelRes.slot.regularPlayerIds.length, 14);
    expect(cancelRes.slot.isRegular('p15'), isTrue);
    expect(cancelRes.slot.substitutePlayerIds, ['p16']);

    // Verify participant subcollection reflects cancellation and promotion.
    final p2Doc = await db
        .collection(FsPaths.matchSlots)
        .doc(matchId)
        .collection(FsPaths.roster)
        .doc('p2')
        .get();
    expect(p2Doc.data()?[ParticipantFields.status], 'CANCELLED');

    final p15Doc = await db
        .collection(FsPaths.matchSlots)
        .doc(matchId)
        .collection(FsPaths.roster)
        .doc('p15')
        .get();
    expect(p15Doc.data()?[ParticipantFields.playerType], 'REGULAR');
    expect(p15Doc.data()?[ParticipantFields.status], 'BOOKED');
  });
}
