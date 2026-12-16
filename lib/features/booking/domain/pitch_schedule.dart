import 'booking_policy.dart';

/// Pitch-local calendar helpers.
///
/// Instants are always stored and compared in UTC. For display and for
/// "which day / which hour" questions we convert to *pitch-local wall time*,
/// represented as a `DateTime.utc(...)` whose fields are the local wall-clock
/// values. This keeps results identical no matter which time zone the phone is
/// set to.
class PitchSchedule {
  const PitchSchedule._();

  static const Duration _offset = BookingPolicy.pitchUtcOffset;

  /// Converts a real instant to pitch-local wall time.
  static DateTime toLocalWall(DateTime instant) =>
      instant.toUtc().add(_offset);

  /// Converts a pitch-local wall time back to a real UTC instant.
  static DateTime fromLocalWall(DateTime wall) => DateTime.utc(
        wall.year,
        wall.month,
        wall.day,
        wall.hour,
        wall.minute,
      ).subtract(_offset);

  /// Pitch-local calendar day (wall time, midnight) containing [instant].
  static DateTime dayOf(DateTime instant) {
    final wall = toLocalWall(instant);
    return DateTime.utc(wall.year, wall.month, wall.day);
  }

  /// The bookable days, starting with today.
  static List<DateTime> bookableDays(DateTime now) {
    final today = dayOf(now);
    return List.generate(
      BookingPolicy.bookingHorizonDays,
      (i) => DateTime.utc(today.year, today.month, today.day + i),
    );
  }

  /// All kickoff instants (UTC) for the given pitch-local [day].
  static List<DateTime> kickoffsFor(DateTime day) => [
        for (var h = BookingPolicy.firstKickoffHour;
            h <= BookingPolicy.lastKickoffHour;
            h++)
          fromLocalWall(DateTime.utc(day.year, day.month, day.day, h)),
      ];

  /// UTC range `[start, end)` covering the given pitch-local [day].
  static (DateTime, DateTime) dayRange(DateTime day) {
    final start = fromLocalWall(DateTime.utc(day.year, day.month, day.day));
    return (start, start.add(const Duration(days: 1)));
  }

  /// Whether [start] is a legal kickoff: on the hour, inside opening hours,
  /// and inside the booking horizon.
  static bool isValidKickoff(DateTime start, DateTime now) {
    final wall = toLocalWall(start);
    if (wall.minute != 0 || wall.second != 0 || wall.millisecond != 0) {
      return false;
    }
    if (wall.hour < BookingPolicy.firstKickoffHour ||
        wall.hour > BookingPolicy.lastKickoffHour) {
      return false;
    }
    final horizonEnd = PitchSchedule.dayRange(bookableDays(now).last).$2;
    return start.isBefore(horizonEnd);
  }
}
