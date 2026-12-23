import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/match_repository.dart';
import '../domain/booking_exceptions.dart';
import '../domain/match_slot.dart';
import '../domain/participation.dart';
import '../domain/pitch_schedule.dart';
import '../domain/player_profile.dart';
import '../domain/roster_engine.dart';

// =============================================================================
// Repository
// =============================================================================

final matchRepositoryProvider = Provider<MatchRepository>((ref) {
  return MatchRepository(
    ref.watch(firestoreProvider),
    clock: ref.watch(clockProvider),
  );
});

// =============================================================================
// Calendar state
// =============================================================================

/// Pitch-local day currently shown on the calendar.
class SelectedDayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => PitchSchedule.dayOf(ref.read(clockProvider)());

  void select(DateTime day) => state = day;
}

final selectedDayProvider =
    NotifierProvider<SelectedDayNotifier, DateTime>(SelectedDayNotifier.new);

/// The bookable days (today + horizon). Recomputed when the date rolls over.
final bookableDaysProvider = Provider<List<DateTime>>((ref) {
  final now = ref.watch(nowProvider).value ?? ref.read(clockProvider)();
  return PitchSchedule.bookableDays(now);
});

/// Real-time hourly slots of a day.
final daySlotsProvider =
    StreamProvider.autoDispose.family<List<MatchSlot>, DateTime>((ref, day) {
  return ref.watch(matchRepositoryProvider).watchDay(day);
});

/// Real-time single slot, keyed by kickoff instant (UTC).
final slotProvider =
    StreamProvider.autoDispose.family<MatchSlot, DateTime>((ref, startTime) {
  return ref
      .watch(matchRepositoryProvider)
      .watchSlot(MatchSlot.matchIdFor(startTime), startTime);
});

/// Active roster with contact details — only for registered players.
final rosterProvider = StreamProvider.autoDispose
    .family<List<Participation>, String>((ref, matchId) {
  return ref.watch(matchRepositoryProvider).watchRoster(matchId);
});

// =============================================================================
// Current player
// =============================================================================

/// Signed-in user id (null while signed out / loading).
final bookingUidProvider =
    Provider<String?>((ref) => ref.watch(authUidProvider).value);

final myProfileProvider = StreamProvider<PlayerProfile?>((ref) {
  final uid = ref.watch(bookingUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(matchRepositoryProvider).watchProfile(uid);
});

final myActiveBookingsProvider = StreamProvider<List<Participation>>((ref) {
  final uid = ref.watch(bookingUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(matchRepositoryProvider).watchMyActiveBookings(uid);
});

// =============================================================================
// Commands
// =============================================================================

/// Match ids with a booking / cancellation currently in flight. The UI uses
/// this to show spinners and to block double taps.
class PendingActionsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void start(String matchId) => state = {...state, matchId};
  void finish(String matchId) => state = {...state}..remove(matchId);
}

final pendingActionsProvider =
    NotifierProvider<PendingActionsNotifier, Set<String>>(
        PendingActionsNotifier.new);

/// Entry point for the booking UI (sequence diagram SD-01: `BookingService`).
class BookingService {
  BookingService(this._ref);

  final Ref _ref;

  MatchRepository get _repo => _ref.read(matchRepositoryProvider);

  String _requireUid() {
    final uid = _ref.read(bookingUidProvider);
    if (uid == null) throw const NotSignedInException();
    return uid;
  }

  Future<BookingOutcome> book(MatchSlot slot) =>
      _run(slot.matchId, () => _repo.book(uid: _requireUid(), startTime: slot.startTime));

  Future<CancellationOutcome> cancel(MatchSlot slot) =>
      _run(slot.matchId, () => _repo.cancel(uid: _requireUid(), matchId: slot.matchId));

  Future<T> _run<T>(String matchId, Future<T> Function() action) async {
    final pending = _ref.read(pendingActionsProvider.notifier);
    if (_ref.read(pendingActionsProvider).contains(matchId)) {
      throw const BookingFailedException('request already in progress');
    }
    pending.start(matchId);
    try {
      return await action();
    } finally {
      pending.finish(matchId);
    }
  }
}

final bookingServiceProvider = Provider<BookingService>(BookingService.new);

/// Older installations have no metadata document and retain normal booking.
final pitchProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(firestoreProvider).doc('fields/main').snapshots().map(
        (doc) => (
          name: doc.data()?['name'] as String? ?? 'F-order',
          open: doc.data()?['active'] as bool? ?? true,
        ),
      );
});
