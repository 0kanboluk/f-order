import 'ban_policy.dart';

/// Represents the collection of no-show reports against
///    one player in a specific match
class NoShowReport {
  /// Identifier of the associated match
  final String matchId;

  /// Firebase UID of the reported player
  final String targetUid;

  /// Unique identifiers of users who submitted a report
  final Set<String> reporterIds;

  /// Creates an immutable report record
  NoShowReport({
    required this.matchId,
    required this.targetUid,
    Iterable<String> reporterIds = const [],
  }) : reporterIds = Set<String>.unmodifiable(reporterIds);

  /// Returns the number of independent reports
  int get reportCount => reporterIds.length;

  /// Checks whether a user has already submitted a report
  bool hasReported(String reporterUid) {
    return reporterIds.contains(reporterUid);
  }

  /// Checks whether the report threshold has been reached
  bool get hasReachedThreshold {
    return BanPolicy.shouldApplyBan(reporterIds);
  }

  /// Returns a new report record containing the additional reporter
  ///
  /// Duplicate reports and self-reporting are prohibited
  /// Match membership and reporting time are checked separately
  NoShowReport addReporter(String reporterUid) {
    if (reporterUid.trim().isEmpty) {
      throw ArgumentError('Reporter UID is required');
    }

    if (reporterUid == targetUid) {
      throw StateError('Self-reporting is not allowed');
    }

    if (hasReported(reporterUid)) {
      throw StateError('User has already submitted a report');
    }

    return NoShowReport(
      matchId: matchId,
      targetUid: targetUid,
      reporterIds: {...reporterIds, reporterUid},
    );
  }
}
