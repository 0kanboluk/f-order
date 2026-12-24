import 'package:forder/core/language.dart';

import '../../../core/stadium.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../application/booking_providers.dart';
import '../domain/pitch_schedule.dart';
import 'booking_format.dart';
import 'notification_inbox.dart';
import 'widgets/calendar_header.dart';
import 'widgets/slot_card.dart';
import '../../identity_ban/presentation/profile_screen.dart';

/// Main dashboard: daily hourly pitch calendar (Core Booking UI)
class BookingCalendarScreen extends ConsumerWidget {
  const BookingCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pitch = ref.watch(pitchProvider).value;
    final days = ref.watch(bookableDaysProvider);
    var day = ref.watch(selectedDayProvider);
    // If the date rolled over while the app was open, fall back to today
    if (!days.contains(day)) day = days.first;

    final slotsAsync = ref.watch(daySlotsProvider(day));
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final isToday = day == PitchSchedule.dayOf(now);

    return Scaffold(
      body: Stadium(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
                      child: Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          const StadiumTitle(),
                          Row(
                            children: [
                              IconButton.filledTonal(
                                tooltip: context.words.notifications,
                                icon: const Icon(Icons.notifications_outlined),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const NotificationInbox(),
                                  ),
                                ),
                              ),
                              const LanguageButton(),
                              const Spacer(),
                              IconButton.filledTonal(
                                tooltip: context.words.profile,
                                icon: const Icon(Icons.person_outline),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ProfileScreen(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (pitch != null && pitch.name != 'F-order')
                    SliverToBoxAdapter(
                      child: Center(
                        child: Text(
                          pitch.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: DaySelector()),
                  if (pitch?.open == false)
                    SliverToBoxAdapter(
                      child: ListTile(title: Text(context.words.paused)),
                    ),
                  const SliverToBoxAdapter(child: ArrivalRuleBanner()),
                  const SliverToBoxAdapter(child: BookingRestrictionBanner()),
                  const SliverToBoxAdapter(child: NextMatchCard()),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                      child: Text(
                        BookingFormat.dayLong(context.words.code, day),
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  slotsAsync.when(
                    loading: () => const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            context.words.pick(
                              'Could not load the calendar.',
                              'Takvim yüklenemedi.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                    data: (slots) {
                      // Hide matches that already finished today.
                      final visible = isToday
                          ? slots.where((s) => s.endTime.isAfter(now)).toList()
                          : slots;
                      if (visible.isEmpty) {
                        return SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(child: Text(context.words.tomorrow)),
                        );
                      }
                      return SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                        sliver: SliverList.builder(
                          itemCount: visible.length,
                          itemBuilder: (_, i) => SlotCard(slot: visible[i]),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
