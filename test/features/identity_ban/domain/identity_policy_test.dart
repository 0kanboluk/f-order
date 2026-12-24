import 'package:flutter_test/flutter_test.dart';
import 'package:forder/features/identity_ban/domain/ban_policy.dart';
import 'package:forder/features/identity_ban/domain/profile_validator.dart';
import 'package:forder/features/identity_ban/domain/no_show_report.dart';

void main() {
  group('BanPolicy', () {
    final start = DateTime.utc(2026, 12, 16, 18);
    final end = start.add(const Duration(hours: 1));

    // Test the reporting window boundaries
    bool isOpen(DateTime now) =>
        BanPolicy.isReportingOpen(now: now, matchStart: start, matchEnd: end);

    test('Rejects reporting before the window opens', () {
      expect(isOpen(start.subtract(const Duration(minutes: 11))), isFalse);
    });

    test('Opens reporting exactly ten minutes before kickoff', () {
      expect(isOpen(start.subtract(const Duration(minutes: 10))), isTrue);
    });

    test('Allows reporting during the match', () {
      expect(isOpen(start.add(const Duration(minutes: 30))), isTrue);
    });

    test('Closes reporting exactly at match end', () {
      expect(isOpen(end), isFalse);
    });

    test('Allows reports between regular players', () {
      expect(
        BanPolicy.canReport(
          reporterUid: 'player1',
          targetUid: 'player2',
          regularPlayerIds: ['player1', 'player2'],
        ),
        isTrue,
      );
    });

    test('Rejects self-reporting', () {
      expect(
        BanPolicy.canReport(
          reporterUid: 'player1',
          targetUid: 'player1',
          regularPlayerIds: ['player1'],
        ),
        isFalse,
      );
    });

    test('Rejects reporters outside the regular lineup', () {
      expect(
        BanPolicy.canReport(
          reporterUid: 'substitute',
          targetUid: 'player1',
          regularPlayerIds: ['player1', 'player2'],
        ),
        isFalse,
      );
    });

    test('Rejects targets outside the regular lineup', () {
      expect(
        BanPolicy.canReport(
          reporterUid: 'player1',
          targetUid: 'substitute',
          regularPlayerIds: ['player1', 'player2'],
        ),
        isFalse,
      );
    });

    test('Three independent reports do not trigger a ban', () {
      expect(BanPolicy.shouldApplyBan(['a', 'b', 'c']), isFalse);
    });

    test('Four independent reports trigger a ban', () {
      expect(BanPolicy.shouldApplyBan(['a', 'b', 'c', 'd']), isTrue);
    });

    test('Duplicate reporter IDs do not increase the threshold', () {
      expect(BanPolicy.shouldApplyBan(['a', 'b', 'c', 'a']), isFalse);
    });

    test('Ban expiration is exactly seven days later', () {
      expect(
        BanPolicy.calculateBanUntil(start),
        start.add(const Duration(days: 7)),
      );
    });
  });

  group('NoShowReport', () {
    late NoShowReport report;

    setUp(() {
      report = NoShowReport(
        matchId: 'match1',
        targetUid: 'target',
        reporterIds: ['player1'],
      );
    });

    test('Counts only unique reporters', () {
      final record = NoShowReport(
        matchId: 'match1',
        targetUid: 'target',
        reporterIds: ['a', 'a', 'b'],
      );

      expect(record.reportCount, 2);
    });

    test('Adds a reporter without modifying the original record', () {
      final updated = report.addReporter('player2');

      expect(report.reportCount, 1);
      expect(updated.reportCount, 2);
      expect(updated.hasReported('player2'), isTrue);
    });

    test('Rejects duplicate reports', () {
      expect(() => report.addReporter('player1'), throwsStateError);
    });

    test('Rejects self-reporting', () {
      expect(() => report.addReporter('target'), throwsStateError);
    });

    test('Rejects empty reporter IDs', () {
      expect(() => report.addReporter(''), throwsArgumentError);
    });

    test('Triggers the threshold after four unique reports', () {
      final updated = report
          .addReporter('player2')
          .addReporter('player3')
          .addReporter('player4');

      expect(updated.hasReachedThreshold, isTrue);
    });
  });

  group('ProfileValidator', () {
    test('Accepts a valid full name', () {
      expect(ProfileValidator.validateFullName('Test Student'), isNull);
    });

    test('Spark identifiers normalize Turkish names and whitespace', () {
      final email = ProfileValidator.accountEmail(
        '  İpek   YILMAZ ',
        'A',
        '304',
      );
      expect(email, ProfileValidator.accountEmail('ipek yılmaz', 'A', '304'));
      expect(
        email,
        ProfileValidator.accountEmail('I\u0307pek Yılmaz', 'A', '304'),
      );
      expect(
        email,
        isNot(ProfileValidator.accountEmail('İpek Yilmaz', 'A', '304')),
      );
      expect(
        email,
        ProfileValidator.accountEmail('İpek Yılmaz', ' a ', ' 304 '),
      );
      expect(
        email,
        isNot(ProfileValidator.accountEmail('İpek Yılmaz', 'B', '304')),
      );
      expect(
        email,
        isNot(ProfileValidator.accountEmail('İpek Yılmaz', 'A', '305')),
      );
      expect(email, matches(RegExp(r'^[a-f0-9]{64}@pin[.]forder[.]invalid$')));
    });

    test('Rejects empty full names', () {
      expect(ProfileValidator.validateFullName('   '), isNotNull);
    });

    test('Accepts international and local Turkish phone numbers', () {
      expect(ProfileValidator.validatePhoneNumber('+905551234567'), isNull);
      expect(ProfileValidator.validatePhoneNumber('0555 123 45 67'), isNull);
      expect(ProfileValidator.validatePhoneNumber('5551234567'), isNull);
      expect(
        ProfileValidator.normalizePhoneNumber('0555 123 45 67'),
        '+905551234567',
      );
    });

    test('Rejects invalid phone numbers', () {
      expect(ProfileValidator.validatePhoneNumber('123'), isNotNull);
    });

    test('Validates dormitory blocks', () {
      expect(ProfileValidator.validateDormBlock('A'), isNull);
      expect(ProfileValidator.validateDormBlock(''), isNotNull);
    });

    test('Validates room numbers', () {
      expect(ProfileValidator.validateRoomNumber('204'), isNull);
      expect(ProfileValidator.validateRoomNumber(''), isNotNull);
    });

    test('Validates email addresses', () {
      expect(ProfileValidator.validateEmail('student@example.com'), isNull);

      expect(ProfileValidator.validateEmail('invalid-email'), isNotNull);
    });

    test('Accepts exactly six ASCII digits and preserves leading zeroes', () {
      expect(ProfileValidator.validatePassword('001234'), isNull);
      for (final invalid in ['1234567', '12345a', '１２３４５６', '12345 ']) {
        expect(ProfileValidator.validatePassword(invalid), isNotNull);
      }

      expect(ProfileValidator.validatePassword('12345'), isNotNull);
    });

    test('Validates password confirmation', () {
      expect(
        ProfileValidator.validatePasswordConfirmation('password', 'password'),
        isNull,
      );

      expect(
        ProfileValidator.validatePasswordConfirmation('different', 'password'),
        isNotNull,
      );
    });
  });
}
