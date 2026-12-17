import 'package:flutter_test/flutter_test.dart';
import 'package:forder/features/identity_ban/domain/app_user.dart';

/// Unit tests for the AppUser domain entity
void main() {
  // Fixed reference time to ensure deterministic test results
  final now = DateTime.utc(2026, 12, 16, 12);

  /// Creates a test user with configurable account properties
  AppUser createUser({
    String fullName = 'Ali Yilmaz',
    bool isActive = true,
    DateTime? banUntil,
  }) {
    return AppUser(
      uid: 'user_001',
      fullName: fullName,
      phoneNumber: '+905551234567',
      dormBlock: 'A',
      roomNumber: '304',
      isActive: isActive,
      banUntil: banUntil,
    );
  }

  // Tests the default state of a newly registered user
  group('Constructor', () {
    test('UT-01: New user has default account values', () {
      final user = createUser();

      expect(user.isActive, isTrue);
      expect(user.banUntil, isNull);
      expect(user.noShowCount, 0);
    });
  });

  // Tests whether a ban is active at a given time
  group('isBanned', () {
    test('UT-02: User without a ban is not banned', () {
      final user = createUser();

      expect(user.isBanned(now), isFalse);
    });

    test('UT-03: User with a future ban expiration is banned', () {
      final user = createUser(banUntil: now.add(const Duration(days: 7)));

      expect(user.isBanned(now), isTrue);
    });

    test('UT-04: Expired ban is no longer active', () {
      final user = createUser(banUntil: now.subtract(const Duration(days: 1)));

      expect(user.isBanned(now), isFalse);
    });

    test('UT-05: Ban expires at the exact expiration time', () {
      final user = createUser(banUntil: now);

      expect(user.isBanned(now), isFalse);
    });
  });

  // Tests the calculation of the remaining ban duration
  group('remainingBan', () {
    test('UT-06: Returns the remaining ban duration', () {
      final user = createUser(banUntil: now.add(const Duration(days: 3)));

      expect(user.remainingBan(now), const Duration(days: 3));
    });

    test('UT-07: Expired ban returns zero duration', () {
      final user = createUser(banUntil: now.subtract(const Duration(days: 1)));

      expect(user.remainingBan(now), Duration.zero);
    });

    test('UT-08: No ban returns zero duration', () {
      final user = createUser();

      expect(user.remainingBan(now), Duration.zero);
    });
  });

  // Tests whether all mandatory profile fields are populated
  group('isComplete', () {
    test('UT-09: Complete profile returns true', () {
      final user = createUser();

      expect(user.isComplete, isTrue);
    });

    test('UT-10: Empty name returns false', () {
      final user = createUser(fullName: '');

      expect(user.isComplete, isFalse);
    });

    test('UT-11: Whitespace-only name returns false', () {
      final user = createUser(fullName: '   ');

      expect(user.isComplete, isFalse);
    });
  });

  // Tests the basic domain-level booking eligibility rules
  group('canBook', () {
    test('UT-12: Active and eligible user can book', () {
      final user = createUser();

      expect(user.canBook(now), isTrue);
    });

    test('UT-13: Inactive user cannot book', () {
      final user = createUser(isActive: false);

      expect(user.canBook(now), isFalse);
    });

    test('UT-14: Banned user cannot book', () {
      final user = createUser(banUntil: now.add(const Duration(days: 7)));

      expect(user.canBook(now), isFalse);
    });

    test('UT-15: User with incomplete profile cannot book', () {
      final user = createUser(fullName: '');

      expect(user.canBook(now), isFalse);
    });
  });
}
