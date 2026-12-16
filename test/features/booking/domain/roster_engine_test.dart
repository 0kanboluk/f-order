import 'package:flutter_test/flutter_test.dart';

import 'package:f_order/features/booking/domain/booking_enums.dart';
import 'package:f_order/features/booking/domain/booking_exceptions.dart';
import 'package:f_order/features/booking/domain/booking_policy.dart';
import 'package:f_order/features/booking/domain/match_slot.dart';
import 'package:f_order/features/booking/domain/pitch_schedule.dart';
import 'package:f_order/features/booking/domain/player_profile.dart';
import 'package:f_order/features/booking/domain/roster_engine.dart';

void main() {
  // Kickoff: 2026-12-31 18:00 pitch-local (UTC+3) => 15:00 UTC.
  final kickoff = DateTime.utc(2026, 12, 31, 15, 0);
  final oneHourBefore = kickoff.subtract(const Duration(hours: 1));
  final nineMinsBefore = kickoff.subtract(const Duration(minutes: 9));
  final tenMinsBefore = kickoff.subtract(const Duration(minutes: 10));
  final midMatch = kickoff.add(const Duration(minutes: 30));
  final afterMatch = kickoff.add(const Duration(hours: 1));

  PlayerProfile makeProfile({
    String uid = 'u1',
    bool isActive = true,
    DateTime? banUntil,
    String fullName = 'Okan Boluk',
    String phoneNumber = '+905538299414',
    String dormBlock = 'C',
    String roomNumber = '813',
  }) =>
      PlayerProfile(
        uid: uid,
        fullName: fullName,
        phoneNumber: phoneNumber,
        dormBlock: dormBlock,
        roomNumber: roomNumber,
        isActive: isActive,
        banUntil: banUntil,
      );

  group('MatchSlot lifecycle & availability (SMD-01)', () {
    test('virtual slot starts OPEN with 0/14 regulars and 0/2 subs', () {
      final slot = MatchSlot.virtual(kickoff);
      expect(slot.isPersisted, isFalse);
      expect(slot.matchId, 'slot_${kickoff.millisecondsSinceEpoch}');
      expect(slot.endTime, kickoff.add(BookingPolicy.matchDuration));
      expect(slot.availability, SlotAvailability.open);
      expect(slot.isRegularFull, isFalse);
      expect(slot.isFull, isFalse);
    });

    test('statusAt transitions UPCOMING -> IN_PROGRESS -> COMPLETED', () {
      final slot = MatchSlot.virtual(kickoff);
      expect(slot.statusAt(oneHourBefore), MatchStatus.upcoming);
      expect(slot.statusAt(kickoff), MatchStatus.inProgress);
      expect(slot.statusAt(midMatch), MatchStatus.inProgress);
      expect(slot.statusAt(afterMatch), MatchStatus.completed);
    });

    test('10-minute arrival / cancellation / reporting windows', () {
      final slot = MatchSlot.virtual(kickoff);
      // 1 hour before: can cancel, reporting not open yet.
      expect(slot.isCancellationAllowed(oneHourBefore), isTrue);
      expect(slot.isReportingWindowOpen(oneHourBefore), isFalse);

      // Exactly 10 minutes before: cancellation closes, reporting opens.
      expect(slot.isCancellationAllowed(tenMinsBefore), isFalse);
      expect(slot.isReportingWindowOpen(tenMinsBefore), isTrue);

      // 9 minutes before: booking still open until kickoff, reporting open.
      expect(slot.isBookingOpen(nineMinsBefore), isTrue);
      expect(slot.isCancellationAllowed(nineMinsBefore), isFalse);
      expect(slot.isReportingWindowOpen(nineMinsBefore), isTrue);

      // During match: booking closed, reporting open.
      expect(slot.isBookingOpen(midMatch), isFalse);
      expect(slot.isReportingWindowOpen(midMatch), isTrue);

      // After match: everything closed.
      expect(slot.isReportingWindowOpen(afterMatch), isFalse);
    });
  });

  group('PitchSchedule', () {
    test('generates 7 bookable days and 15 hourly slots (09:00..23:00)', () {
      final days = PitchSchedule.bookableDays(oneHourBefore);
      expect(days.length, BookingPolicy.bookingHorizonDays);
      final kickoffs = PitchSchedule.kickoffsFor(days.first);
      expect(kickoffs.length, 15);
      expect(PitchSchedule.toLocalWall(kickoffs.first).hour, 9);
      expect(PitchSchedule.toLocalWall(kickoffs.last).hour, 23);
    });

    test('validates legal vs illegal kickoff times', () {
      expect(PitchSchedule.isValidKickoff(kickoff, oneHourBefore), isTrue);
      // Off-the-hour kickoff
      expect(
        PitchSchedule.isValidKickoff(
          kickoff.add(const Duration(minutes: 30)),
          oneHourBefore,
        ),
        isFalse,
      );
      // 08:00 pitch-local (before opening hour 09:00)
      final early = PitchSchedule.fromLocalWall(DateTime.utc(2026, 12, 10, 8));
      expect(PitchSchedule.isValidKickoff(early, oneHourBefore), isFalse);
      // Beyond 7-day booking horizon
      final tooFar = kickoff.add(const Duration(days: 10));
      expect(PitchSchedule.isValidKickoff(tooFar, oneHourBefore), isFalse);
    });
  });

  group('RosterEngine.ensureEligible', () {
    test('accepts complete, active, non-banned profile', () {
      expect(
        () => RosterEngine.ensureEligible(makeProfile(), oneHourBefore),
        returnsNormally,
      );
    });

    test('rejects missing or incomplete profile', () {
      expect(
        () => RosterEngine.ensureEligible(null, oneHourBefore),
        throwsA(isA<ProfileMissingException>()),
      );
      expect(
        () => RosterEngine.ensureEligible(
          makeProfile(roomNumber: '  '),
          oneHourBefore,
        ),
        throwsA(isA<ProfileMissingException>()),
      );
    });

    test('rejects inactive account', () {
      expect(
        () => RosterEngine.ensureEligible(
          makeProfile(isActive: false),
          oneHourBefore,
        ),
        throwsA(isA<AccountInactiveException>()),
      );
    });

    test('rejects actively banned user, allows once ban expires', () {
      final banned = makeProfile(
        banUntil: oneHourBefore.add(const Duration(days: 3)),
      );
      expect(
        () => RosterEngine.ensureEligible(banned, oneHourBefore),
        throwsA(isA<UserBannedException>()),
      );

      final expiredBan = makeProfile(
        banUntil: oneHourBefore.subtract(const Duration(minutes: 1)),
      );
      expect(
        () => RosterEngine.ensureEligible(expiredBan, oneHourBefore),
        returnsNormally,
      );
    });
  });

  group('RosterEngine.book (SD-01 & SMD-01 14+2 capacity)', () {
    test('fills 14 regulars, then 2 substitutes, then rejects 17th player', () {
      var slot = MatchSlot.virtual(kickoff);

      // 14 regulars
      for (var i = 1; i <= 14; i++) {
        final outcome = RosterEngine.book(slot, 'r$i', oneHourBefore);
        expect(outcome.playerType, PlayerType.regular);
        slot = outcome.slot;
      }
      expect(slot.regularCount, 14);
      expect(slot.substituteCount, 0);
      expect(slot.availability, SlotAvailability.substitutesOnly);

      // 2 substitutes
      final sub1 = RosterEngine.book(slot, 's1', oneHourBefore);
      expect(sub1.playerType, PlayerType.substitute);
      slot = sub1.slot;
      expect(slot.substitutePosition('s1'), 1);
      expect(slot.availability, SlotAvailability.substitutesOnly);

      final sub2 = RosterEngine.book(slot, 's2', oneHourBefore);
      expect(sub2.playerType, PlayerType.substitute);
      slot = sub2.slot;
      expect(slot.substitutePosition('s2'), 2);
      expect(slot.availability, SlotAvailability.full);
      expect(slot.isFull, isTrue);

      // 17th player rejected
      expect(
        () => RosterEngine.book(slot, 'extra', oneHourBefore),
        throwsA(isA<MatchFullException>()),
      );
    });

    test('prevents double booking by the same user', () {
      final first = RosterEngine.book(
        MatchSlot.virtual(kickoff),
        'u1',
        oneHourBefore,
      );
      expect(
        () => RosterEngine.book(first.slot, 'u1', oneHourBefore),
        throwsA(isA<AlreadyBookedException>()),
      );
    });

    test('rejects booking at or after kickoff', () {
      expect(
        () => RosterEngine.book(MatchSlot.virtual(kickoff), 'u1', kickoff),
        throwsA(isA<BookingClosedException>()),
      );
    });
  });

  group('RosterEngine.cancel (AD-02 FIFO substitute promotion)', () {
    MatchSlot fullSlot() {
      var slot = MatchSlot.virtual(kickoff);
      for (var i = 1; i <= 14; i++) {
        slot = RosterEngine.book(slot, 'r$i', oneHourBefore).slot;
      }
      slot = RosterEngine.book(slot, 's1', oneHourBefore).slot;
      slot = RosterEngine.book(slot, 's2', oneHourBefore).slot;
      return slot;
    }

    test('regular cancellation promotes FIRST substitute (FIFO)', () {
      final slot = fullSlot();
      final outcome = RosterEngine.cancel(slot, 'r3', oneHourBefore);

      expect(outcome.promotedUid, 's1');
      expect(outcome.slot.regularCount, 14);
      expect(outcome.slot.substituteCount, 1);
      expect(outcome.slot.isRegular('r3'), isFalse);
      expect(outcome.slot.isRegular('s1'), isTrue);
      expect(outcome.slot.substitutePlayerIds, ['s2']);
      expect(outcome.slot.availability, SlotAvailability.substitutesOnly);
    });

    test('second regular cancellation promotes remaining substitute', () {
      final afterFirst = RosterEngine.cancel(fullSlot(), 'r1', oneHourBefore);
      final afterSecond =
          RosterEngine.cancel(afterFirst.slot, 'r2', oneHourBefore);

      expect(afterSecond.promotedUid, 's2');
      expect(afterSecond.slot.regularCount, 14);
      expect(afterSecond.slot.substituteCount, 0);
      expect(afterSecond.slot.isRegular('s2'), isTrue);
      expect(afterSecond.slot.availability, SlotAvailability.substitutesOnly);

      // Third cancellation with no subs waiting transitions back to OPEN.
      final afterThird =
          RosterEngine.cancel(afterSecond.slot, 'r3', oneHourBefore);
      expect(afterThird.promotedUid, isNull);
      expect(afterThird.slot.regularCount, 13);
      expect(afterThird.slot.availability, SlotAvailability.open);
    });

    test('substitute cancellation leaves regular squad untouched', () {
      final slot = fullSlot();
      final outcome = RosterEngine.cancel(slot, 's1', oneHourBefore);

      expect(outcome.promotedUid, isNull);
      expect(outcome.slot.regularCount, 14);
      expect(outcome.slot.substitutePlayerIds, ['s2']);
      expect(outcome.slot.substitutePosition('s2'), 1);
    });

    test('rejects cancellation inside 10-minute arrival window', () {
      final slot = fullSlot();
      expect(
        () => RosterEngine.cancel(slot, 'r1', tenMinsBefore),
        throwsA(isA<CancellationClosedException>()),
      );
      expect(
        () => RosterEngine.cancel(slot, 'r1', nineMinsBefore),
        throwsA(isA<CancellationClosedException>()),
      );
    });

    test('rejects cancellation by non-registered user', () {
      final slot = fullSlot();
      expect(
        () => RosterEngine.cancel(slot, 'stranger', oneHourBefore),
        throwsA(isA<NotBookedException>()),
      );
    });
  });
}
