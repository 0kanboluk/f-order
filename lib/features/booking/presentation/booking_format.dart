import 'package:intl/intl.dart';

import '../domain/pitch_schedule.dart';

/// Formats instants in pitch-local time, independent of the device time zone.
class BookingFormat {
  const BookingFormat._();

  static final _hm = DateFormat('HH:mm');
  static final _dayShort = DateFormat('EEE');
  static final _dayLong = DateFormat('EEEE, d MMMM');
  static final _monthYear = DateFormat('MMMM yyyy');
  static final _dateTime = DateFormat('d MMM, HH:mm');

  static String time(DateTime instant) =>
      _hm.format(PitchSchedule.toLocalWall(instant));

  static String timeRange(DateTime start, DateTime end) =>
      '${time(start)} – ${time(end)}';

  static String dateTime(DateTime instant) =>
      _dateTime.format(PitchSchedule.toLocalWall(instant));

  /// [day] is a pitch-local wall date (see [PitchSchedule.dayOf]).
  static String weekdayShort(DateTime day) => _dayShort.format(day);
  static String dayLong(DateTime day) => _dayLong.format(day);
  static String monthYear(DateTime day) => _monthYear.format(day);

  /// Pitch-local calendar day of an instant.
  static DateTime pitchDay(DateTime instant) => PitchSchedule.dayOf(instant);

  static String duration(Duration d) {
    if (d.inDays >= 1) return '${d.inDays}d ${d.inHours % 24}h';
    if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
    return '${d.inMinutes.clamp(1, 59)}m';
  }
}
