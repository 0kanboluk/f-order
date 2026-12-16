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

/// Horizontal day picker covering the booking horizon.
class DaySelector extends ConsumerWidget {
  const DaySelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(bookableDaysProvider);
    final selected = ref.watch(selectedDayProvider);

    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final day = days[i];
          return ChoiceChip(
            selected: day == selected,
            onSelected: (_) =>
                ref.read(selectedDayProvider.notifier).select(day),
            label: Text(
              i == 0
                  ? 'Today'
                  : i == 1
                      ? 'Tomorrow'
                      : '${BookingFormat.weekdayShort(day)} ${day.day}',
            ),
          );
        },
      ),
    );
  }
}
