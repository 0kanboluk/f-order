/// Time-based lifecycle of a match (class diagram: `MatchStatus`).
enum MatchStatus { upcoming, inProgress, completed }

/// Capacity-based state of an upcoming match (state machine SMD-01:
/// OPEN → SUBSTITUTES_ONLY → FULL).
enum SlotAvailability { open, substitutesOnly, full }

/// Role of a player inside a match (class diagram: `PlayerType`).
enum PlayerType {
  regular,
  substitute;

  String get wireName => name.toUpperCase();

  static PlayerType fromWire(String value) =>
      PlayerType.values.firstWhere((e) => e.wireName == value);
}

/// Lifecycle of a single player's participation (class diagram:
/// `ParticipationStatus`). ATTENDED / NO_SHOW are set by the Identity, Trust &
/// Ban module after the match.
enum ParticipationStatus {
  booked,
  cancelled,
  attended,
  noShow;

  String get wireName => switch (this) {
        ParticipationStatus.booked => 'BOOKED',
        ParticipationStatus.cancelled => 'CANCELLED',
        ParticipationStatus.attended => 'ATTENDED',
        ParticipationStatus.noShow => 'NO_SHOW',
      };

  static ParticipationStatus fromWire(String value) =>
      ParticipationStatus.values.firstWhere((e) => e.wireName == value);
}
