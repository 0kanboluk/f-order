import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forder/features/identity_ban/data/report_repository.dart';

void main() {
  group('ReportRepository', () {
    late FakeFirebaseFirestore db;
    late ReportRepository repository;

    final now = DateTime.utc(2026, 12, 16, 18, 15);
    final start = DateTime.utc(2026, 12, 16, 18);
    final end = start.add(const Duration(hours: 1));

    const matchId = 'match1';
    const targetUid = 'target';

    const players = [
      targetUid,
      'player1',
      'player2',
      'player3',
      'player4',
      'player5',
    ];

    // Creates an isolated database before each test
    setUp(() async {
      db = FakeFirebaseFirestore();

      repository = ReportRepository(db, clock: () => now);

      await db.collection('match_slots').doc(matchId).set({
        'startTime': Timestamp.fromDate(start),
        'endTime': Timestamp.fromDate(end),
        'regularPlayerIds': players,
        'substitutePlayerIds': ['substitute'],
      });

      for (final uid in [...players, 'substitute']) {
        await db.collection('users').doc(uid).set({
          'isActive': true,
          'banUntil': null,
          'noShowCount': 0,
        });
      }
    });

    // Submits a report using a predefined match and target
    Future<void> report(String reporterUid) async {
      await repository.submitReport(
        matchId: matchId,
        reporterUid: reporterUid,
        targetUid: targetUid,
      );
    }

    // Reads the persisted report record
    Future<Map<String, dynamic>?> readReport() async {
      final snapshot = await db
          .collection('match_slots')
          .doc(matchId)
          .collection('reports')
          .doc(targetUid)
          .get();

      return snapshot.data();
    }

    // Reads the reported user's profile
    Future<Map<String, dynamic>> readTarget() async {
      final snapshot = await db.collection('users').doc(targetUid).get();

      return snapshot.data()!;
    }

    test('Stores a valid report', () async {
      await report('player1');

      final data = await readReport();

      expect(data!['reporterIds'], ['player1']);
      expect(data['banApplied'], isFalse);
    });

    test('Rejects duplicate reports', () async {
      await report('player1');

      await expectLater(report('player1'), throwsStateError);

      final data = await readReport();
      expect(data!['reporterIds'], ['player1']);
    });

    test('Rejects self-reporting', () async {
      await expectLater(report(targetUid), throwsStateError);

      expect(await readReport(), isNull);
    });

    test('Rejects substitute players as reporters', () async {
      await expectLater(report('substitute'), throwsStateError);

      expect(await readReport(), isNull);
    });

    test('Rejects inactive reporters', () async {
      await db.collection('users').doc('player1').update({'isActive': false});

      await expectLater(report('player1'), throwsStateError);

      expect(await readReport(), isNull);
    });

    test('Rejects reports after the match ends', () async {
      repository = ReportRepository(db, clock: () => end);

      await expectLater(report('player1'), throwsStateError);

      expect(await readReport(), isNull);
    });

    test('Does not ban a player after three reports', () async {
      await report('player1');
      await report('player2');
      await report('player3');

      final target = await readTarget();

      expect(target['banUntil'], isNull);
      expect(target['noShowCount'], 0);
    });

    test('Fourth independent report applies a seven-day ban', () async {
      for (final uid in ['player1', 'player2', 'player3', 'player4']) {
        await report(uid);
      }

      final target = await readTarget();
      final data = await readReport();

      final banUntil = target['banUntil'] as Timestamp;

      expect(banUntil.toDate().toUtc(), now.add(const Duration(days: 7)));

      expect(target['noShowCount'], 1);
      expect(data!['banApplied'], isTrue);
      expect(data['reporterIds'], hasLength(4));
    });

    test('Fifth report does not apply a second ban', () async {
      for (final uid in [
        'player1',
        'player2',
        'player3',
        'player4',
        'player5',
      ]) {
        await report(uid);
      }

      final target = await readTarget();
      final data = await readReport();

      expect(target['noShowCount'], 1);
      expect(data!['reporterIds'], hasLength(5));

      expect(
        (target['banUntil'] as Timestamp).toDate().toUtc(),
        now.add(const Duration(days: 7)),
      );
    });

    test('Preserves an existing longer ban', () async {
      final existingBan = now.add(const Duration(days: 14));

      await db.collection('users').doc(targetUid).update({
        'banUntil': Timestamp.fromDate(existingBan),
      });

      for (final uid in ['player1', 'player2', 'player3', 'player4']) {
        await report(uid);
      }

      final target = await readTarget();

      expect((target['banUntil'] as Timestamp).toDate().toUtc(), existingBan);

      expect(target['noShowCount'], 1);
    });
  });
}
