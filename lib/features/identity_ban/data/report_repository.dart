import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/ban_policy.dart';
import '../domain/no_show_report.dart';

/// Manages no-show reports and automatic bans in Cloud Firestore
///
/// Report creation and ban updates are executed atomically
/// Server-side security rules must enforce the same business constraints
class ReportRepository {
  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  ReportRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// Submits an independent no-show report against a regular player
  ///
  /// The fourth valid report triggers a seven-day ban
  /// Returns the updated report record after a successful transaction
  Future<NoShowReport> submitReport({
    required String matchId,
    required String reporterUid,
    required String targetUid,
  }) async {
    final matchRef = _db.collection('match_slots').doc(matchId);
    final reportRef = matchRef.collection('reports').doc(targetUid);

    final reporterRef = _db.collection('users').doc(reporterUid);
    final targetRef = _db.collection('users').doc(targetUid);

    return _db.runTransaction<NoShowReport>((transaction) async {
      // Read all required documents before performing any writes
      final matchSnapshot = await transaction.get(matchRef);
      final reporterSnapshot = await transaction.get(reporterRef);
      final targetSnapshot = await transaction.get(targetRef);
      final reportSnapshot = await transaction.get(reportRef);

      final matchData = matchSnapshot.data();
      final reporterData = reporterSnapshot.data();
      final targetData = targetSnapshot.data();
      final reportData = reportSnapshot.data();

      if (matchData == null) {
        throw StateError('Match not found');
      }

      if (reporterData == null || reporterData['isActive'] != true) {
        throw StateError('Reporter account is not active');
      }

      if (targetData == null) {
        throw StateError('Reported user not found');
      }

      final now = _clock().toUtc();

      final matchStart = (matchData['startTime'] as Timestamp).toDate().toUtc();

      final matchEnd = (matchData['endTime'] as Timestamp).toDate().toUtc();

      final regularPlayerIds = List<String>.from(
        matchData['regularPlayerIds'] as List,
      );

      // Validate the reporting time window
      if (!BanPolicy.isReportingOpen(
        now: now,
        matchStart: matchStart,
        matchEnd: matchEnd,
      )) {
        throw StateError('Reporting window is closed');
      }

      // Only regular players may report another regular player
      if (!BanPolicy.canReport(
        reporterUid: reporterUid,
        targetUid: targetUid,
        regularPlayerIds: regularPlayerIds,
      )) {
        throw StateError('Reporting is not permitted');
      }

      // Load the existing report record
      final existingReport = NoShowReport(
        matchId: matchId,
        targetUid: targetUid,
        reporterIds: List<String>.from(
          reportData?['reporterIds'] as List? ?? [],
        ),
      );

      // Reject duplicate reports and self-reporting
      final updatedReport = existingReport.addReporter(reporterUid);

      final alreadyApplied = reportData?['banApplied'] == true;

      final shouldApplyBan =
          !alreadyApplied && updatedReport.hasReachedThreshold;

      // Save the updated report record
      transaction.set(reportRef, {
        'matchId': matchId,
        'targetUid': targetUid,
        'reporterIds': updatedReport.reporterIds.toList(),
        'banApplied': alreadyApplied || shouldApplyBan,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Apply the ban only once for this match and target
      if (shouldApplyBan) {
        final proposedBanUntil = BanPolicy.calculateBanUntil(now);

        final existingBan = targetData['banUntil'];

        final existingBanUntil = existingBan is Timestamp
            ? existingBan.toDate()
            : null;

        // Never shorten an existing, longer ban
        final banUntil =
            existingBanUntil != null &&
                existingBanUntil.isAfter(proposedBanUntil)
            ? existingBanUntil
            : proposedBanUntil;

        transaction.update(targetRef, {
          'banUntil': Timestamp.fromDate(banUntil),
          'noShowCount': FieldValue.increment(1),
        });
      }

      return updatedReport;
    });
  }

  /// Observes the current report record for a specific player and match
  Stream<NoShowReport?> watchReport({
    required String matchId,
    required String targetUid,
  }) {
    return _db
        .collection('match_slots')
        .doc(matchId)
        .collection('reports')
        .doc(targetUid)
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();

          if (data == null) return null;

          return NoShowReport(
            matchId: matchId,
            targetUid: targetUid,
            reporterIds: List<String>.from(data['reporterIds'] as List? ?? []),
          );
        });
  }
}
