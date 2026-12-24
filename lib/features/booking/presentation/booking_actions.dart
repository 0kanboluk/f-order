import 'package:forder/core/language.dart';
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
    BuildContext context,
    WidgetRef ref,
    MatchSlot slot,
  ) async {
    final words = context.words;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final outcome = await ref.read(bookingServiceProvider).book(slot);
      final when = BookingFormat.dateTime(words.code, slot.startTime);
      final position =
          outcome.slot.substitutePosition(_uid(ref)) ??
          outcome.slot.substituteCount;
      final text = outcome.playerType == PlayerType.regular
          ? words.pick(
              "You're in! Regular player for $when. Arrive 10 minutes early.",
              "$when maçında asil kadrodasın. 10 dakika erken gel.",
            )
          : words.pick(
              'Regular squad is full — you are substitute #$position for $when. You will be promoted automatically if a spot opens.',
              '$when maçı için $position. yedeksin. Sıran geldiğinde otomatik olarak asil kadroya geçeceksin.',
            );
      _show(messenger, text);
    } on BookingException catch (e) {
      _show(messenger, _failure(e, words), isError: true);
    }
  }

  static Future<void> cancel(
    BuildContext context,
    WidgetRef ref,
    MatchSlot slot,
  ) async {
    final words = context.words;
    final messenger = ScaffoldMessenger.of(context);
    final when = BookingFormat.dateTime(words.code, slot.startTime);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.words.cancelTitle),
        content: Text(
          words.pick(
                'You will lose your spot for $when.',
                '$when maçı için yerini kaybedeceksin.',
              ) +
              (slot.isRegular(_uid(ref)) && slot.substituteCount > 0
                  ? words.pick(
                      '\n\nThe first substitute will take your place.',
                      '\n\nİlk yedek senin yerine geçecek.',
                    )
                  : ''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.words.keep),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.words.cancelBooking),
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
            ? words.cancelled
            : words.cancelledPromotion,
      );
    } on BookingException catch (e) {
      _show(messenger, _failure(e, words), isError: true);
    }
  }

  static String _failure(BookingException error, AppStrings words) {
    if (!words.tr) return error.message;
    return switch (error) {
      NotSignedInException() => 'Rezervasyon için giriş yap.',
      ProfileMissingException() => words.incomplete,
      AccountInactiveException() => words.inactiveHint,
      UserBannedException() =>
        '${BookingFormat.dateTime(words.code, error.banUntil)} tarihine kadar rezervasyon yapamazsın.',
      AlreadyBookedException() => 'Bu maça zaten kayıtlısın.',
      MatchFullException() => 'Asil ve yedek kadro dolu.',
      BookingClosedException() => 'Bu maç için kayıt kapandı.',
      InvalidSlotException() => 'Bu saat için rezervasyon yapılamıyor.',
      NotBookedException() => 'Bu maça kayıtlı değilsin.',
      CancellationClosedException() =>
        'Maça 10 dakika kala iptal süresi sona erer.',
      BookingFailedException() => 'İşlem tamamlanamadı. Tekrar dene.',
    };
  }

  static String _uid(WidgetRef ref) => ref.read(bookingUidProvider) ?? '';

  static void _show(
    ScaffoldMessengerState messenger,
    String text, {
    bool isError = false,
  }) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: isError ? Colors.red.shade700 : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}
