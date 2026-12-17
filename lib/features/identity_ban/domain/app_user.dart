/// Represents a registered user of the F-order application
///
/// Contains personal information, account status and ban-related data
/// This domain entity is independent of Firebase
class AppUser {
  /// Unique user identifier provided by Firebase Authentication
  final String uid;

  /// User's full name
  final String fullName;

  /// Phone number in international format
  final String phoneNumber;

  /// Dormitory block identifier
  final String dormBlock;

  /// Dormitory room number
  final String roomNumber;

  /// Indicates whether the user's account is active
  final bool isActive;

  /// Ban expiration date. Null if no ban has been assigned
  final DateTime? banUntil;

  /// Number of confirmed no-show incidents
  final int noShowCount;

  /// Account creation timestamp
  final DateTime? createdAt;

  /// Creates a user with the provided profile and account information
  ///
  /// By default, a new account is active and has no ban
  ///    or confirmed no-show incidents
  const AppUser({
    required this.uid,
    required this.fullName,
    required this.phoneNumber,
    required this.dormBlock,
    required this.roomNumber,
    this.isActive = true,
    this.banUntil,
    this.noShowCount = 0,
    this.createdAt,
  });

  /// Checks whether the user has an active ban at the given time
  ///
  /// Returns false if no ban exists or the ban has expired
  bool isBanned(DateTime now) {
    return banUntil != null && now.isBefore(banUntil!);
  }

  /// Calculates the remaining duration of an active ban
  ///
  /// Returns Duration.zero if the user is not currently banned
  Duration remainingBan(DateTime now) {
    if (!isBanned(now)) {
      return Duration.zero;
    }

    return banUntil!.difference(now);
  }

  /// Checks whether all required profile fields are non-empty
  ///
  /// Whitespace-only values are considered empty
  bool get isComplete {
    return uid.trim().isNotEmpty &&
        fullName.trim().isNotEmpty &&
        phoneNumber.trim().isNotEmpty &&
        dormBlock.trim().isNotEmpty &&
        roomNumber.trim().isNotEmpty;
  }

  /// Checks whether the user meets the basic booking requirements
  ///
  /// The profile must be complete, the account must be active,
  /// and the user must not have an active ban
  ///
  /// Domain-level check, not a security enforcement mechanism
  bool canBook(DateTime now) {
    return isComplete && isActive && !isBanned(now);
  }
}
