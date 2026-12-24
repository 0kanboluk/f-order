import 'package:forder/core/language.dart';

import '../../../../core/stadium.dart';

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
    final canBook =
        (ref.watch(pitchProvider).value?.open ?? true) &&
        (profile?.canBook(now) ?? false);

    final member = myRole != null;
    final upcoming = status == MatchStatus.upcoming;
    final label = switch (status) {
      MatchStatus.inProgress => context.words.live,
      MatchStatus.completed => context.words.finished,
      MatchStatus.upcoming => switch (slot.availability) {
        SlotAvailability.full => context.words.fullSquad,
        SlotAvailability.substitutesOnly => context.words.regularFull,
        SlotAvailability.open => context.words.pick(
          '${slot.regularCapacity - slot.regularCount} regular spots left',
          'Asil kadroda ${slot.regularCapacity - slot.regularCount} boş yer',
        ),
      },
    };
    final hint = member
        ? (myRole == PlayerType.regular
              ? context.words.yourSpot
              : context.words.pick(
                  'Your spot · Sub #${slot.substitutePosition(uid!)}',
                  'Yedek sıran · ${slot.substitutePosition(uid)}',
                ))
        : upcoming && slot.isRegularFull && !slot.isFull
        ? context.words.pick(
            '$label · ${slot.substituteCapacity - slot.substituteCount} sub open',
            '$label · ${slot.substituteCapacity - slot.substituteCount} yedek yeri var',
          )
        : label;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ClipPath(
        clipper: const _TicketClipper(),
        child: Material(
          color: member ? const Color(0xFF113C32) : const Color(0xFF132622),
          child: InkWell(
            onTap: () => SlotDetailsSheet.show(context, slot),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(
                  color: member ? mint : const Color(0xFF354C45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              BookingFormat.timeRange(
                                slot.startTime,
                                slot.endTime,
                              ),
                              style: const TextStyle(
                                fontSize: 24,
                                letterSpacing: -.8,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        fit: FlexFit.tight,
                        child: FittedBox(
                          alignment: Alignment.centerRight,
                          fit: BoxFit.scaleDown,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF091915),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text.rich(
                              TextSpan(
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                                children: [
                                  TextSpan(
                                    text:
                                        '${slot.regularCount}/${slot.regularCapacity}',
                                    style: const TextStyle(color: mint),
                                  ),
                                  TextSpan(
                                    text: context.words.pick(
                                      ' + ${slot.substituteCount}/${slot.substituteCapacity} SUBS',
                                      ' + ${slot.substituteCount}/${slot.substituteCapacity} YEDEK',
                                    ),
                                    style: const TextStyle(color: amber),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.words.upper(hint),
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: .6,
                            color: member
                                ? mint
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: Color(0xFF9BB3AA),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _OccupancyBar(slot: slot),
                  const SizedBox(height: 13),
                  const CustomPaint(
                    size: Size(double.infinity, 1),
                    painter: _Perforation(),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 48,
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
        ),
      ),
    );
  }
}

class _TicketClipper extends CustomClipper<Path> {
  const _TicketClipper();
  @override
  Path getClip(Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(19)),
      );
    final holes = Path();
    for (final x in [0.0, size.width]) {
      holes.addOval(
        Rect.fromCircle(center: Offset(x, size.height - 75), radius: 8),
      );
    }
    return Path.combine(PathOperation.difference, path, holes);
  }

  @override
  bool shouldReclip(_TicketClipper oldClipper) => false;
}

class _Perforation extends CustomPainter {
  const _Perforation();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFF496058);
    for (double x = 0; x < size.width - 4; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Perforation old) => false;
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
      return _label(
        context,
        status == MatchStatus.inProgress
            ? context.words.playing
            : context.words.finished,
      );
    }

    if (myRole != null) {
      if (!slot.isCancellationAllowed(now)) {
        return _label(context, context.words.arrive);
      }
      return OutlinedButton(
        onPressed: () => BookingActions.cancel(context, ref, slot),
        child: Text(context.words.cancel),
      );
    }

    if (slot.isFull) return _label(context, context.words.full);

    final label = slot.isRegularFull
        ? context.words.joinSub
        : context.words.book;
    return FilledButton(
      onPressed: canBook ? () => BookingActions.book(context, ref, slot) : null,
      style: slot.isRegularFull
          ? FilledButton.styleFrom(
              backgroundColor: amber,
              foregroundColor: const Color(0xFF362003),
            )
          : null,
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
    );
  }

  Widget _label(BuildContext context, String text) => Center(
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

class _OccupancyBar extends StatelessWidget {
  const _OccupancyBar({required this.slot});
  final MatchSlot slot;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.words.pick(
      '${slot.regularCount} of ${slot.regularCapacity} regular, ${slot.substituteCount} of ${slot.substituteCapacity} substitutes',
      '${slot.regularCapacity} asil kontenjanının ${slot.regularCount} tanesi, ${slot.substituteCapacity} yedek kontenjanının ${slot.substituteCount} tanesi dolu',
    ),
    child: Row(
      children: [
        for (int i = 0; i < slot.regularCapacity; i++)
          _seat(i < slot.regularCount, mint),
        const SizedBox(width: 7),
        for (int i = 0; i < slot.substituteCapacity; i++)
          _seat(i < slot.substituteCount, amber),
      ],
    ),
  );
  Widget _seat(bool filled, Color color) => Expanded(
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      height: 24,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: color.withValues(alpha: filled ? .88 : .09),
        border: Border.all(color: color.withValues(alpha: filled ? 1 : .38)),
      ),
      child: filled
          ? const Icon(Icons.check, size: 11, color: Color(0xFF0A2720))
          : null,
    ),
  );
}
