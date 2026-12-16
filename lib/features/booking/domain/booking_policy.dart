/// Central configuration for the Core Booking Engine.
///
/// Every business rule that the booking engine enforces is defined here so the
/// numbers live in exactly one place on the client. The same values are
/// mirrored in `firestore.rules` (server-side enforcement) — if you change a
/// value here, change it there too.
class BookingPolicy {
  const BookingPolicy._();

  /// Maximum number of regular (starting) players per match.
  static const int regularCapacity = 14;

  /// Maximum number of substitute (waitlist) players per match.
  static const int substituteCapacity = 2;

  /// Every match occupies exactly one hourly block.
  static const Duration matchDuration = Duration(hours: 1);

  /// First kickoff of the day (pitch-local hour, inclusive).
  static const int firstKickoffHour = 9;

  /// Last kickoff of the day (pitch-local hour, inclusive). A 23:00 kickoff
  /// ends at midnight.
  static const int lastKickoffHour = 23;

  /// How many days ahead (including today) students can book.
  static const int bookingHorizonDays = 7;

  /// Players must be at the pitch this long before kickoff ("10-minute rule").
  /// The no-show reporting window opens at the same moment.
  static const Duration arrivalLeadTime = Duration(minutes: 10);

  /// Cancelling is no longer allowed once the arrival window opens. This stops
  /// a player from dodging no-show reports with a last-second cancellation.
  static const Duration cancellationCutoff = arrivalLeadTime;

  /// The pitch is in Türkiye (UTC+3, no DST since 2016). All slot times are
  /// computed in pitch-local time, independent of the device's time zone.
  static const Duration pitchUtcOffset = Duration(hours: 3);
}
