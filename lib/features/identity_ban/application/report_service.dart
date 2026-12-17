import 'package:firebase_auth/firebase_auth.dart';

import '../data/report_repository.dart';
import '../domain/no_show_report.dart';

/// Coordinates no-show reporting for authenticated users
class ReportService {
  final FirebaseAuth _auth;
  final ReportRepository _repository;

  ReportService(this._auth, this._repository);

  /// Submits a report using the authenticated user's identity
  ///
  /// The reporter UID is obtained directly from Firebase Authentication
  Future<NoShowReport> reportNoShow({
    required String matchId,
    required String targetUid,
  }) async {
    final currentUser = _auth.currentUser;

    if (currentUser == null) {
      throw StateError('Authentication required');
    }

    if (matchId.trim().isEmpty || targetUid.trim().isEmpty) {
      throw ArgumentError('Match ID and target UID are required');
    }

    return _repository.submitReport(
      matchId: matchId,
      reporterUid: currentUser.uid,
      targetUid: targetUid,
    );
  }

  /// Observes the report status of a player in a specific match
  Stream<NoShowReport?> watchReport({
    required String matchId,
    required String targetUid,
  }) {
    return _repository.watchReport(matchId: matchId, targetUid: targetUid);
  }
}
