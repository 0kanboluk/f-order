import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../application/booking_providers.dart';
import '../../domain/booking_policy.dart';
import '../../domain/match_slot.dart';
import '../booking_format.dart';
import 'slot_details_sheet.dart';

/// Persistent "arrive 10 minutes early" rule reminder (SDP risk #2).
class ArrivalRuleBanner extends StatelessWidget {
  const ArrivalRuleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.tertiaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.alarm, size: 20, color: scheme.onTertiaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Be at the pitch ${BookingPolicy.arrivalLeadTime.inMinutes} '
              'minutes before kickoff. No-shows can be reported by teammates '
              'and lead to a booking ban.',
              style: TextStyle(color: scheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown while the player cannot book (ban countdown, inactive or
/// incomplete profile — activity diagram AD-01).
class BookingRestrictionBanner extends ConsumerWidget {
  const BookingRestrictionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    if (profileAsync.isLoading) return const SizedBox.shrink();
    final profile = profileAsync.value;

    final String? text;
    if (profile == null || !profile.isComplete) {
      text = 'Complete your registration (name, phone, block, room) to book.';
    } else if (!profile.isActive) {
      text = 'Your account is inactive. Contact dorm management.';
    } else if (profile.isBanned(now)) {
      text = 'Booking ban active — '
          '${BookingFormat.duration(profile.remainingBan(now))} remaining '
          '(until ${BookingFormat.dateTime(profile.banUntil!)}).';
    } else {
      text = null;
    }
    if (text == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: Colors.red.shade50,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.gpp_bad, color: Colors.red.shade700),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: Colors.red.shade900)),
          ),
        ],
      ),
    );
  }
}

/// "Your next match" summary card.
class NextMatchCard extends ConsumerWidget {
  const NextMatchCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myActiveBookingsProvider).value ?? const [];
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final next = bookings
        .where((p) => p.matchStartTime
            .add(BookingPolicy.matchDuration)
            .isAfter(now))
        .firstOrNull;
    if (next == null) return const SizedBox.shrink();

    final slot = MatchSlot.virtual(next.matchStartTime);
    final theme = Theme.of(context);
    final live = slot.isReportingWindowOpen(now);

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        onTap: () => SlotDetailsSheet.show(context, slot),
        leading: Icon(live ? Icons.sports_soccer : Icons.event_available),
        title: Text(
          live ? 'Match window is open' : 'Your next match',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${BookingFormat.weekdayShort(BookingFormat.pitchDay(slot.startTime))} '
          '${BookingFormat.timeRange(slot.startTime, slot.endTime)} · '
          '${next.isRegular ? 'Regular player' : 'Substitute'}'
          '${bookings.length > 1 ? ' · +${bookings.length - 1} more' : ''}',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

/// Interactive calendar picker covering the 7-day booking horizon.
///
/// Displays a true Monday–Sunday calendar grid (either the week rows covering
/// the bookable window or the full month) with today, selected day, bookable
/// window, and existing-booking indicators clearly marked.
class DaySelector extends ConsumerStatefulWidget {
  const DaySelector({super.key});

  @override
  ConsumerState<DaySelector> createState() => _DaySelectorState();
}

class _DaySelectorState extends ConsumerState<DaySelector> {
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  bool _showFullMonth = false;
  DateTime? _visibleMonth;

  DateTime _monthStart(DateTime day) => DateTime.utc(day.year, day.month, 1);

  DateTime _mondayOf(DateTime day) =>
      day.subtract(Duration(days: day.weekday - DateTime.monday));

  List<List<DateTime>> _weekRowsForHorizon(List<DateTime> bookableDays) {
    final firstMonday = _mondayOf(bookableDays.first);
    final lastDay = bookableDays.last;
    final lastSunday = lastDay.add(
      Duration(days: DateTime.sunday - lastDay.weekday),
    );
    final rows = <List<DateTime>>[];
    var cursor = firstMonday;
    while (!cursor.isAfter(lastSunday)) {
      rows.add(
        List.generate(
          7,
          (i) => DateTime.utc(cursor.year, cursor.month, cursor.day + i),
        ),
      );
      cursor = DateTime.utc(cursor.year, cursor.month, cursor.day + 7);
    }
    return rows;
  }

  List<List<DateTime>> _monthRows(DateTime month) {
    final first = DateTime.utc(month.year, month.month, 1);
    final last = DateTime.utc(month.year, month.month + 1, 0);
    final gridStart = _mondayOf(first);
    final gridEnd = last.add(Duration(days: DateTime.sunday - last.weekday));
    final rows = <List<DateTime>>[];
    var cursor = gridStart;
    while (!cursor.isAfter(gridEnd)) {
      rows.add(
        List.generate(
          7,
          (i) => DateTime.utc(cursor.year, cursor.month, cursor.day + i),
        ),
      );
      cursor = DateTime.utc(cursor.year, cursor.month, cursor.day + 7);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final days = ref.watch(bookableDaysProvider);
    final selected = ref.watch(selectedDayProvider);
    final bookings = ref.watch(myActiveBookingsProvider).value ?? const [];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final today = days.first;
    final bookableSet = days.toSet();
    final bookedDays = {
      for (final b in bookings) BookingFormat.pitchDay(b.matchStartTime),
    };

    final minMonth = _monthStart(days.first);
    final maxMonth = _monthStart(days.last);
    final activeMonth = _visibleMonth ?? _monthStart(selected);
    final clampedMonth = activeMonth.isBefore(minMonth)
        ? minMonth
        : activeMonth.isAfter(maxMonth)
        ? maxMonth
        : activeMonth;

    final rows = _showFullMonth
        ? _monthRows(clampedMonth)
        : _weekRowsForHorizon(days);

    final headerLabel = _showFullMonth || minMonth == maxMonth
        ? BookingFormat.monthYear(clampedMonth)
        : '${BookingFormat.monthYear(minMonth)} – ${BookingFormat.monthYear(maxMonth)}';

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.calendar_month, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    headerLabel,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (_showFullMonth && minMonth != maxMonth) ...[
                  IconButton(
                    tooltip: 'Previous month',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_left, size: 20),
                    onPressed: clampedMonth.isAfter(minMonth)
                        ? () => setState(() => _visibleMonth = minMonth)
                        : null,
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_right, size: 20),
                    onPressed: clampedMonth.isBefore(maxMonth)
                        ? () => setState(() => _visibleMonth = maxMonth)
                        : null,
                  ),
                ],
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => setState(() {
                    _showFullMonth = !_showFullMonth;
                    _visibleMonth = _monthStart(selected);
                  }),
                  icon: Icon(
                    _showFullMonth ? Icons.view_week_outlined : Icons.grid_view,
                    size: 16,
                  ),
                  label: Text(_showFullMonth ? 'Week' : 'Month'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final label in _weekdays)
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (final week in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    for (final day in week)
                      Expanded(
                        child: _CalendarDayCell(
                          day: day,
                          isSelected: day == selected,
                          isToday: day == today,
                          isBookable: bookableSet.contains(day),
                          isInVisibleMonth:
                              !_showFullMonth ||
                              (day.month == clampedMonth.month &&
                                  day.year == clampedMonth.year),
                          hasBooking: bookedDays.contains(day),
                          onTap: bookableSet.contains(day)
                              ? () => ref
                                    .read(selectedDayProvider.notifier)
                                    .select(day)
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendItem(
                  color: scheme.primaryContainer,
                  borderColor: scheme.primary,
                  label: 'Bookable (7 days)',
                ),
                const SizedBox(width: 16),
                _LegendItem(color: scheme.primary, label: 'Selected'),
                if (bookedDays.isNotEmpty) ...[
                  const SizedBox(width: 16),
                  _LegendItem(
                    color: scheme.tertiary,
                    isDot: true,
                    label: 'Your match',
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.isBookable,
    required this.isInVisibleMonth,
    required this.hasBooking,
    required this.onTap,
  });

  final DateTime day;
  final bool isSelected;
  final bool isToday;
  final bool isBookable;
  final bool isInVisibleMonth;
  final bool hasBooking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Color? bgColor;
    final BoxBorder? border;
    final Color textColor;

    if (isSelected) {
      bgColor = scheme.primary;
      border = null;
      textColor = scheme.onPrimary;
    } else if (isToday) {
      bgColor = scheme.primaryContainer.withValues(alpha: 0.45);
      border = Border.all(color: scheme.primary, width: 1.5);
      textColor = scheme.primary;
    } else if (isBookable) {
      bgColor = scheme.primaryContainer.withValues(alpha: 0.28);
      border = null;
      textColor = scheme.onSurface;
    } else {
      bgColor = null;
      border = null;
      textColor = scheme.onSurface.withValues(
        alpha: isInVisibleMonth ? 0.28 : 0.14,
      );
    }

    return Center(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: bgColor,
            shape: BoxShape.circle,
            border: border,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: textColor,
                  fontWeight: isSelected || isToday || isBookable
                      ? FontWeight.w700
                      : FontWeight.normal,
                ),
              ),
              if (hasBooking)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    color: isSelected ? scheme.onPrimary : scheme.tertiary,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.borderColor,
    this.isDot = false,
  });

  final Color color;
  final Color? borderColor;
  final String label;
  final bool isDot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isDot ? 7 : 10,
          height: isDot ? 7 : 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: borderColor != null
                ? Border.all(color: borderColor!, width: 1)
                : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
