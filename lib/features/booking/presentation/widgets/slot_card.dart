import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers.dart';
import '../../application/booking_providers.dart';
import '../../domain/booking_enums.dart';
import '../../domain/match_slot.dart';
import '../booking_actions.dart';
import '../booking_format.dart';
import 'slot_details_sheet.dart';

/// One hourly block on the calendar: time, 14 + 2 occupancy, and a one-tap
/// action (Book / Join as substitute / Cancel).
class SlotCard extends ConsumerWidget {
  const SlotCard({super.key, required this.slot});

  final MatchSlot slot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final uid = ref.watch(bookingUidProvider);
    final profile = ref.watch(myProfileProvider).value;
    final pending = ref.watch(pendingActionsProvider).contains(slot.matchId);
    final theme = Theme.of(context);

    final status = slot.statusAt(now);
    final myRole = uid == null ? null : slot.roleOf(uid);
    final canBook = (ref.watch(pitchProvider).value?.open ?? true) &&
        (profile?.canBook(now) ?? false);

    return Card(
      clipBehavior: Clip.antiAlias,
      color: myRole != null ? theme.colorScheme.primaryContainer : null,
      child: InkWell(
        onTap: () => SlotDetailsSheet.show(context, slot),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          BookingFormat.timeRange(slot.startTime, slot.endTime),
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        _StatusChip(slot: slot, status: status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _OccupancyBar(slot: slot),
                    if (myRole != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        myRole == PlayerType.regular
                            ? 'You are a regular player'
                            : 'You are substitute #${slot.substitutePosition(uid!)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 112,
                child: _ActionButton(
                  slot: slot,
                  status: status,
                  myRole: myRole,
                  canBook: canBook,
                  pending: pending,
                  now: now,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends ConsumerWidget {
  const _ActionButton({
    required this.slot,
    required this.status,
    required this.myRole,
    required this.canBook,
    required this.pending,
    required this.now,
  });

  final MatchSlot slot;
  final MatchStatus status;
  final PlayerType? myRole;
  final bool canBook;
  final bool pending;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pending) {
      return const Center(
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }

    if (status != MatchStatus.upcoming) {
      return _label(context,
          status == MatchStatus.inProgress ? 'Playing now' : 'Finished');
    }

    if (myRole != null) {
      if (!slot.isCancellationAllowed(now)) {
        return _label(context, 'Be at the pitch!');
      }
      return OutlinedButton(
        onPressed: () => BookingActions.cancel(context, ref, slot),
        child: const Text('Cancel'),
      );
    }

    if (slot.isFull) return _label(context, 'Full');

    final label = slot.isRegularFull ? 'Join as sub' : 'Book';
    return FilledButton(
      onPressed: canBook ? () => BookingActions.book(context, ref, slot) : null,
      style: slot.isRegularFull
          ? FilledButton.styleFrom(
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
            )
          : null,
      child: Text(label, maxLines: 1),
    );
  }

  Widget _label(BuildContext context, String text) => Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.slot, required this.status});

  final MatchSlot slot;
  final MatchStatus status;

  @override
  Widget build(BuildContext context) {
    final (String text, Color color) = switch (status) {
      MatchStatus.inProgress => ('LIVE', Colors.red.shade600),
      MatchStatus.completed => ('DONE', Colors.grey.shade600),
      MatchStatus.upcoming => switch (slot.availability) {
          SlotAvailability.open => ('OPEN', Colors.green.shade700),
          SlotAvailability.substitutesOnly => ('SUBS ONLY', Colors.orange.shade800),
          SlotAvailability.full => ('FULL', Colors.grey.shade700),
        },
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _OccupancyBar extends StatelessWidget {
  const _OccupancyBar({required this.slot});

  final MatchSlot slot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.sports_soccer, size: 14, color: theme.colorScheme.primary),
            const SizedBox(width: 4),
            Text('${slot.regularCount}/${slot.regularCapacity} regular',
                style: textStyle),
            const SizedBox(width: 12),
            Icon(Icons.event_seat, size: 14, color: Colors.orange.shade700),
            const SizedBox(width: 4),
            Text('${slot.substituteCount}/${slot.substituteCapacity} subs',
                style: textStyle),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: slot.totalCount / slot.totalCapacity,
            minHeight: 6,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            color: slot.isRegularFull
                ? Colors.orange.shade700
                : theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}
