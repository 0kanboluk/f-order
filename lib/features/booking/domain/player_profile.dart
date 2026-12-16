/// The booking engine's read-only view of a user (`users/{uid}`).
///
/// The full `User` entity is owned by the Identity, Trust & Ban module. The
/// booking engine only depends on the fields below — this is the contract
/// between the two modules.
class PlayerProfile {
  const PlayerProfile({
    required this.uid,
    required this.fullName,
    required this.phoneNumber,
    required this.dormBlock,
    required this.roomNumber,
    this.isActive = true,
    this.banUntil,
  });

  final String uid;
  final String fullName;
  final String phoneNumber;
  final String dormBlock;
  final String roomNumber;
  final bool isActive;
  final DateTime? banUntil;

  bool get isComplete =>
      fullName.trim().isNotEmpty &&
      phoneNumber.trim().isNotEmpty &&
      dormBlock.trim().isNotEmpty &&
      roomNumber.trim().isNotEmpty;

  bool isBanned(DateTime now) => banUntil != null && now.isBefore(banUntil!);

  bool canBook(DateTime now) => isComplete && isActive && !isBanned(now);

  Duration remainingBan(DateTime now) =>
      isBanned(now) ? banUntil!.difference(now) : Duration.zero;

  /// e.g. "Okan B. (A-214)"
  String get displayName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final short = parts.length > 1
        ? '${parts.first} ${parts.last.substring(0, 1)}.'
        : parts.first;
    return '$short ($dormBlock-$roomNumber)';
  }
}
