import 'booking_enums.dart';
import 'booking_exceptions.dart';
import 'match_slot.dart';
import 'player_profile.dart';

/// Result of a successful booking.
class BookingOutcome {
  const BookingOutcome(this.slot, this.playerType);

  /// The slot after the booking was applied.
  final MatchSlot slot;

  /// Whether the player got a regular or a substitute spot.
  final PlayerType playerType;
}

/// Result of a successful cancellation.
class CancellationOutcome {
  const CancellationOutcome(this.slot, {this.promotedUid});

  /// The slot after the cancellation was applied.
  final MatchSlot slot;

  /// The substitute who was promoted to the regular squad, if any.
  final String? promotedUid;
}

/// Pure, side-effect-free implementation of the 14 + 2 booking rules
/// (sequence diagram SD-01, activity diagram AD-02, state machine SMD-01).
///
/// The repository runs these functions *inside* a Firestore transaction on
/// freshly-read data, so whatever they decide is committed atomically. Because
/// they are pure they are also trivially unit-testable.
class RosterEngine {
  const RosterEngine._();

  /// Checks that [profile] is allowed to book at all.
  static void ensureEligible(PlayerProfile? profile, DateTime now) {
    if (profile == null || !profile.isComplete) {
      throw const ProfileMissingException();
    }
    if (!profile.isActive) throw const AccountInactiveException();
    if (profile.isBanned(now)) throw UserBannedException(profile.banUntil!);
  }

  /// Applies a booking for [uid]:
  /// * regular list not full → append to regular list;
  /// * regular full, substitutes not full → append to substitute queue;
  /// * otherwise → [MatchFullException].
  static BookingOutcome book(MatchSlot slot, String uid, DateTime now) {
    if (!slot.isBookingOpen(now)) throw const BookingClosedException();
    if (slot.hasPlayer(uid)) throw const AlreadyBookedException();

    if (!slot.isRegularFull) {
      return BookingOutcome(
        slot.copyWith(regularPlayerIds: [...slot.regularPlayerIds, uid]),
        PlayerType.regular,
      );
    }
    if (slot.substituteCount < slot.substituteCapacity) {
      return BookingOutcome(
        slot.copyWith(substitutePlayerIds: [...slot.substitutePlayerIds, uid]),
        PlayerType.substitute,
      );
    }
    throw const MatchFullException();
  }

  /// Applies a cancellation for [uid] (activity diagram AD-02):
  /// * substitute → removed from the queue;
  /// * regular → removed, and the first substitute (FIFO) is promoted.
  static CancellationOutcome cancel(MatchSlot slot, String uid, DateTime now) {
    if (!slot.hasPlayer(uid)) throw const NotBookedException();
    if (!slot.isCancellationAllowed(now)) {
      throw const CancellationClosedException();
    }

    if (slot.isSubstitute(uid)) {
      return CancellationOutcome(slot.copyWith(
        substitutePlayerIds:
            slot.substitutePlayerIds.where((id) => id != uid).toList(),
      ));
    }

    final regulars = slot.regularPlayerIds.where((id) => id != uid).toList();
    final subs = [...slot.substitutePlayerIds];
    String? promoted;
    if (subs.isNotEmpty) {
      promoted = subs.removeAt(0);
      regulars.add(promoted);
    }
    return CancellationOutcome(
      slot.copyWith(regularPlayerIds: regulars, substitutePlayerIds: subs),
      promotedUid: promoted,
    );
  }
}
