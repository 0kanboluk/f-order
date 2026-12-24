import 'package:intl/intl.dart';

import '../domain/pitch_schedule.dart';

/// Formats instants in pitch-local time, independent of the device time zone.
class BookingFormat {
  const BookingFormat._();

  static final _hm = DateFormat('HH:mm');

  static String time(DateTime instant) =>
      _hm.format(PitchSchedule.toLocalWall(instant));

  static String timeRange(DateTime start, DateTime end) =>
      '${time(start)} – ${time(end)}';

  static String dateTime(String locale, DateTime instant) => DateFormat(
    'd MMM, HH:mm',
    locale,
  ).format(PitchSchedule.toLocalWall(instant));

  /// [day] is a pitch-local wall date (see [PitchSchedule.dayOf]).
  static String weekdayShort(String locale, DateTime day) =>
      DateFormat('EEE', locale).format(day);
  static String dayLong(String locale, DateTime day) => DateFormat(
    locale == 'tr' ? 'd MMMM EEEE' : 'EEEE, d MMMM',
    locale,
  ).format(day);

  /// Pitch-local calendar day of an instant.
  static DateTime pitchDay(DateTime instant) => PitchSchedule.dayOf(instant);

  static String duration(String locale, Duration d) {
    if (locale == 'tr') {
      if (d.inDays >= 1) return '${d.inDays} gün ${d.inHours % 24} sa';
      if (d.inHours >= 1) return '${d.inHours} sa ${d.inMinutes % 60} dk';
      return '${d.inMinutes.clamp(1, 59)} dk';
    }
    if (d.inDays >= 1) return '${d.inDays}d ${d.inHours % 24}h';
    if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m';
    return '${d.inMinutes.clamp(1, 59)}m';
  }
}
