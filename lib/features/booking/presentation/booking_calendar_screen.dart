import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../application/booking_providers.dart';
import '../domain/pitch_schedule.dart';
import 'booking_format.dart';
import 'widgets/calendar_header.dart';
import 'widgets/slot_card.dart';
import '../../identity_ban/presentation/profile_screen.dart';

/// Main dashboard: daily hourly pitch calendar (Core Booking UI)
class BookingCalendarScreen extends ConsumerWidget {
  const BookingCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(bookableDaysProvider);
    var day = ref.watch(selectedDayProvider);
    // If the date rolled over while the app was open, fall back to today
    if (!days.contains(day)) day = days.first;

    final slotsAsync = ref.watch(daySlotsProvider(day));
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final isToday = day == PitchSchedule.dayOf(now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('F-order'),
        actions: [
          // Opens the identity module's user profile
          IconButton(
            tooltip: 'My profile',
            icon: const Icon(Icons.account_circle),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
          ),
        ],
      ),
      body: Column(
        children: [
          const ArrivalRuleBanner(),
          const BookingRestrictionBanner(),
          const NextMatchCard(),
          const DaySelector(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                BookingFormat.dayLong(day),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
          Expanded(
            child: slotsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load the calendar.\n$e',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (slots) {
                // Hide matches that already finished today.
                final visible = isToday
                    ? slots.where((s) => s.endTime.isAfter(now)).toList()
                    : slots;
                if (visible.isEmpty) {
                  return const Center(
                    child: Text('No more matches today. See you tomorrow!'),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                  itemCount: visible.length,
                  itemBuilder: (_, i) => SlotCard(slot: visible[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
