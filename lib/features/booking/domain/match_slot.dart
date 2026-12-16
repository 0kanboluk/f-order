import 'booking_enums.dart';
import 'booking_policy.dart';

/// One hourly match on the pitch (class diagram: `MatchSlot`).
///
/// The two ordered player lists are the single source of truth for capacity:
/// * [regularPlayerIds]   — at most [regularCapacity] (14) entries.
/// * [substitutePlayerIds] — at most [substituteCapacity] (2) entries, kept in
///   FIFO order so the earliest substitute is promoted first.
///
/// A slot that nobody has booked yet does not exist in Firestore. The calendar
/// shows it as a *virtual* slot ([isPersisted] == false) and the first booking
/// creates the document inside the same atomic transaction.
class MatchSlot {
  const MatchSlot({
    required this.matchId,
    required this.startTime,
    required this.endTime,
    this.regularPlayerIds = const [],
    this.substitutePlayerIds = const [],
    this.regularCapacity = BookingPolicy.regularCapacity,
    this.substituteCapacity = BookingPolicy.substituteCapacity,
    this.isPersisted = false,
  });

  /// A not-yet-booked slot for the given kickoff instant.
  factory MatchSlot.virtual(DateTime startTime) {
    final start = startTime.toUtc();
    return MatchSlot(
      matchId: matchIdFor(start),
      startTime: start,
      endTime: start.add(BookingPolicy.matchDuration),
    );
  }

  /// Deterministic document id derived from the kickoff instant. Using the
  /// epoch milliseconds makes the id verifiable by Security Rules, so nobody
  /// can create a slot document whose id and time disagree.
  static String matchIdFor(DateTime startTime) =>
      'slot_${startTime.toUtc().millisecondsSinceEpoch}';

  final String matchId;
  final DateTime startTime;
  final DateTime endTime;
  final List<String> regularPlayerIds;
  final List<String> substitutePlayerIds;
  final int regularCapacity;
  final int substituteCapacity;
  final bool isPersisted;

  // ---------------------------------------------------------------------------
  // Capacity
  // ---------------------------------------------------------------------------

  int get regularCount => regularPlayerIds.length;
  int get substituteCount => substitutePlayerIds.length;
  int get totalCount => regularCount + substituteCount;
  int get totalCapacity => regularCapacity + substituteCapacity;

  bool get isRegularFull => regularCount >= regularCapacity;
  bool get isFull => isRegularFull && substituteCount >= substituteCapacity;

  SlotAvailability get availability {
    if (!isRegularFull) return SlotAvailability.open;
    if (!isFull) return SlotAvailability.substitutesOnly;
    return SlotAvailability.full;
  }

  // ---------------------------------------------------------------------------
  // Membership
  // ---------------------------------------------------------------------------

  bool isRegular(String uid) => regularPlayerIds.contains(uid);
  bool isSubstitute(String uid) => substitutePlayerIds.contains(uid);
  bool hasPlayer(String uid) => isRegular(uid) || isSubstitute(uid);

  PlayerType? roleOf(String uid) {
    if (isRegular(uid)) return PlayerType.regular;
    if (isSubstitute(uid)) return PlayerType.substitute;
    return null;
  }

  /// 1-based queue position of a substitute, or null.
  int? substitutePosition(String uid) {
    final i = substitutePlayerIds.indexOf(uid);
    return i < 0 ? null : i + 1;
  }

  // ---------------------------------------------------------------------------
  // Time windows
  // ---------------------------------------------------------------------------

  MatchStatus statusAt(DateTime now) {
    if (now.isBefore(startTime)) return MatchStatus.upcoming;
    if (now.isBefore(endTime)) return MatchStatus.inProgress;
    return MatchStatus.completed;
  }

  /// Bookings are accepted until kickoff (late substitutes are welcome).
  bool isBookingOpen(DateTime now) => now.isBefore(startTime);

  /// Cancelling closes when the 10-minute arrival window opens.
  bool isCancellationAllowed(DateTime now) =>
      now.isBefore(startTime.subtract(BookingPolicy.cancellationCutoff));

  /// No-show reporting: from 10 minutes before kickoff until the match ends.
  bool isReportingWindowOpen(DateTime now) =>
      !now.isBefore(startTime.subtract(BookingPolicy.arrivalLeadTime)) &&
      now.isBefore(endTime);

  MatchSlot copyWith({
    List<String>? regularPlayerIds,
    List<String>? substitutePlayerIds,
    bool? isPersisted,
  }) =>
      MatchSlot(
        matchId: matchId,
        startTime: startTime,
        endTime: endTime,
        regularPlayerIds: regularPlayerIds ?? this.regularPlayerIds,
        substitutePlayerIds: substitutePlayerIds ?? this.substitutePlayerIds,
        regularCapacity: regularCapacity,
        substituteCapacity: substituteCapacity,
        isPersisted: isPersisted ?? this.isPersisted,
      );

  @override
  String toString() =>
      'MatchSlot($matchId, $startTime, R$regularCount/$regularCapacity, '
      'S$substituteCount/$substituteCapacity)';
}
