import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/booking_providers.dart';
import '../domain/booking_enums.dart';
import '../domain/booking_exceptions.dart';
import '../domain/match_slot.dart';
import 'booking_format.dart';

/// Runs booking / cancellation commands and reports the result via SnackBar.
class BookingActions {
  const BookingActions._();

  static Future<void> book(
      BuildContext context, WidgetRef ref, MatchSlot slot) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final outcome = await ref.read(bookingServiceProvider).book(slot);
      final when = BookingFormat.dateTime(slot.startTime);
      final text = outcome.playerType == PlayerType.regular
          ? "You're in! Regular player for $when. Arrive 10 minutes early."
          : 'Regular squad is full — you are substitute '
              '#${outcome.slot.substitutePosition(_uid(ref)) ?? outcome.slot.substituteCount} '
              'for $when. You will be promoted automatically if a spot opens.';
      _show(messenger, text);
    } on BookingException catch (e) {
      _show(messenger, e.message, isError: true);
    }
  }

  static Future<void> cancel(
      BuildContext context, WidgetRef ref, MatchSlot slot) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel reservation?'),
        content: Text(
          'You will lose your spot for '
          '${BookingFormat.dateTime(slot.startTime)}.'
          '${slot.isRegular(_uid(ref)) && slot.substituteCount > 0 ? '\n\nThe first substitute will take your place.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep my spot'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel reservation'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final outcome = await ref.read(bookingServiceProvider).cancel(slot);
      _show(
        messenger,
        outcome.promotedUid == null
            ? 'Reservation cancelled.'
            : 'Reservation cancelled. A substitute was promoted to the squad.',
      );
    } on BookingException catch (e) {
      _show(messenger, e.message, isError: true);
    }
  }

  static String _uid(WidgetRef ref) =>
      ref.read(bookingUidProvider) ?? '';

  static void _show(ScaffoldMessengerState messenger, String text,
      {bool isError = false}) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: isError ? Colors.red.shade700 : null,
        behavior: SnackBarBehavior.floating,
      ));
  }
}
