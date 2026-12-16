/// Every reason a booking or cancellation can be rejected.
///
/// Thrown by [RosterEngine] (pure rules) and by the repository (eligibility),
/// and surfaced to the UI as a human-readable [message].
sealed class BookingException implements Exception {
  const BookingException();

  String get message;

  @override
  String toString() => '$runtimeType: $message';
}

class NotSignedInException extends BookingException {
  const NotSignedInException();
  @override
  String get message => 'Please sign in to book a match.';
}

class ProfileMissingException extends BookingException {
  const ProfileMissingException();
  @override
  String get message =>
      'Your profile is incomplete. Finish registration before booking.';
}

class AccountInactiveException extends BookingException {
  const AccountInactiveException();
  @override
  String get message => 'Your account is not active. Contact dorm management.';
}

class UserBannedException extends BookingException {
  const UserBannedException(this.banUntil);
  final DateTime banUntil;
  @override
  String get message => 'You are banned from booking until $banUntil.';
}

class AlreadyBookedException extends BookingException {
  const AlreadyBookedException();
  @override
  String get message => 'You are already registered for this match.';
}

class MatchFullException extends BookingException {
  const MatchFullException();
  @override
  String get message =>
      'This match is full (14 regular + 2 substitute players).';
}

class BookingClosedException extends BookingException {
  const BookingClosedException();
  @override
  String get message => 'Booking for this match has closed.';
}

class InvalidSlotException extends BookingException {
  const InvalidSlotException();
  @override
  String get message => 'This time slot is not bookable.';
}

class NotBookedException extends BookingException {
  const NotBookedException();
  @override
  String get message => 'You are not registered for this match.';
}

class CancellationClosedException extends BookingException {
  const CancellationClosedException();
  @override
  String get message =>
      'Cancellation is closed — the 10-minute arrival window has started.';
}

/// Network failure, permission error or exhausted transaction retries.
class BookingFailedException extends BookingException {
  const BookingFailedException([this.details]);
  final String? details;
  @override
  String get message =>
      'Could not complete the request. Please try again.'
      '${details == null ? '' : ' ($details)'}';
}
