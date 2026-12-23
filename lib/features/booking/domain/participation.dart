import 'booking_enums.dart';

/// A player's registration for one match (class diagram: `Participation`).
///
/// Stored at match_slots/{matchId}/roster/{uid}.
class Participation {
  const Participation({
    required this.userId,
    required this.matchId,
    required this.matchStartTime,
    required this.playerType,
    required this.status,
    required this.fullName,
    this.bookedAt,
    this.cancelledAt,
    this.promotedAt,
  });

  /// Document id == user id, so a player has at most one participation per match.
  String get participationId => userId;

  final String userId;
  final String matchId;

  /// Kickoff of the match, denormalised for the "my bookings" query.
  final DateTime matchStartTime;
  final PlayerType playerType;
  final ParticipationStatus status;
  final String fullName;
  final DateTime? bookedAt;
  final DateTime? cancelledAt;
  final DateTime? promotedAt;

  bool get isRegular => playerType == PlayerType.regular;
  bool get isSubstitute => playerType == PlayerType.substitute;
  bool get isActive => status == ParticipationStatus.booked;
}
