/// Defines the business rules for no-show reporting
///    and automatic temporary bans
class BanPolicy {
  const BanPolicy._();

  /// Number of independent reports required to trigger a ban
  static const int requiredReports = 4;

  /// Duration of an automatic no-show ban
  static const Duration banDuration = Duration(days: 7);

  /// Reporting opens ten minutes before the match starts
  static const Duration reportingOffset = Duration(minutes: 10);

  /// Checks whether reporting is currently permitted
  static bool isReportingOpen({
    required DateTime now,
    required DateTime matchStart,
    required DateTime matchEnd,
  }) {
    final opensAt = matchStart.subtract(reportingOffset);

    return !now.isBefore(opensAt) && now.isBefore(matchEnd);
  }

  /// Checks whether both users are regular players
  ///    and prevents users from reporting themselves
  static bool canReport({
    required String reporterUid,
    required String targetUid,
    required List<String> regularPlayerIds,
  }) {
    return reporterUid.isNotEmpty &&
        targetUid.isNotEmpty &&
        reporterUid != targetUid &&
        regularPlayerIds.contains(reporterUid) &&
        regularPlayerIds.contains(targetUid);
  }

  /// Determines whether the independent report threshold is reached
  static bool shouldApplyBan(Iterable<String> reporterIds) {
    return reporterIds.toSet().length >= requiredReports;
  }

  /// Calculates the expiration time of a newly applied ban
  /// Persistent ban timestamps must be validated using trusted server time
  static DateTime calculateBanUntil(DateTime now) {
    return now.add(banDuration);
  }
}
