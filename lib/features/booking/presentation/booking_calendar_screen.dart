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
      appBar: AppBar(
        title: Text(pitch?.name ?? 'F-order', overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationInbox()),
            ),
          ),
          // Opens the identity module's user profile
          IconButton(
            tooltip: 'My profile',
            icon: const Icon(Icons.account_circle),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: CustomScrollView(
            slivers: [
              if (pitch?.open == false)
                const SliverToBoxAdapter(
                  child: ListTile(title: Text('New bookings are paused.')),
                ),
              const SliverToBoxAdapter(child: ArrivalRuleBanner()),
              const SliverToBoxAdapter(child: BookingRestrictionBanner()),
              const SliverToBoxAdapter(child: NextMatchCard()),
              const SliverToBoxAdapter(child: DaySelector()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                  child: Text(
                    BookingFormat.dayLong(day),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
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
                        'Could not load the calendar.\n$e',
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
                    return const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Text('No more matches today. See you tomorrow!'),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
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
    );
  }
}
