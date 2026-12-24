import 'package:forder/core/language.dart';

import '../../../../core/stadium.dart';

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
      color: const Color(0xB0091D18),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.alarm, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.words.pick(
                'Be at the pitch ${BookingPolicy.arrivalLeadTime.inMinutes} min early. No-shows may lead to a ban.',
                'Maçtan ${BookingPolicy.arrivalLeadTime.inMinutes} dk önce sahada ol. Gelmezsen rezervasyon yasağı alabilirsin.',
              ),
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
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
      text = context.words.completeProfile;
    } else if (!profile.isActive) {
      text = context.words.inactiveHint;
    } else if (profile.isBanned(now)) {
      text = context.words.pick(
        'Booking ban active — ${BookingFormat.duration(context.words.code, profile.remainingBan(now))} remaining (until ${BookingFormat.dateTime(context.words.code, profile.banUntil!)}).',
        'Rezervasyon yasağın ${BookingFormat.dateTime(context.words.code, profile.banUntil!)} tarihinde bitecek. Kalan süre: ${BookingFormat.duration(context.words.code, profile.remainingBan(now))}.',
      );
    } else {
      text = null;
    }
    if (text == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.errorContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(
            Icons.gpp_bad,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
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
        .where(
          (p) => p.matchStartTime.add(BookingPolicy.matchDuration).isAfter(now),
        )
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
          live ? context.words.matchOpen : context.words.nextMatch,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${BookingFormat.weekdayShort(context.words.code, BookingFormat.pitchDay(slot.startTime))} '
          '${BookingFormat.timeRange(slot.startTime, slot.endTime)} · '
          '${next.isRegular ? context.words.regular : context.words.sub}'
          '${bookings.length > 1 ? context.words.pick(' · +${bookings.length - 1} more', ' · +${bookings.length - 1} maç') : ''}',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class DaySelector extends ConsumerWidget {
  const DaySelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words=context.words;
    final days = ref.watch(bookableDaysProvider);
    final selected = ref.watch(selectedDayProvider);
    final active = days.contains(selected) ? selected : days.first;
    final booked = {
      for (final p in ref.watch(myActiveBookingsProvider).value ?? const [])
        BookingFormat.pitchDay(p.matchStartTime),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final width = ((constraints.maxWidth - 24) / days.length).clamp(
          52.0 * scale,
          double.infinity,
        );
        return SizedBox(
          height: 26 + 48 * scale,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            itemExtent: width,
            itemBuilder: (context, index) {
              final day = days[index];
              final isSelected = day == active;
              final ink = isSelected ? const Color(0xFF062E24) : Colors.white;
              return Semantics(
                selected: isSelected,
                button: true,
                label:
                    BookingFormat.dayLong(words.code, day) +
                    (booked.contains(day) ? words.booked : ''),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Material(
                    color: isSelected ? mint : const Color(0xEE192D29),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        ref.read(selectedDayProvider.notifier).select(day);
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            index == 0
                                ? words.today
                                : BookingFormat.weekdayShort(
                                    words.code,
                                    day,
                                  ),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                          Text(
                            day.day.toString().padLeft(2, '0'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: ink,
                            ),
                          ),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: booked.contains(day)
                                  ? (isSelected ? ink : mint)
                                  : Colors.transparent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
