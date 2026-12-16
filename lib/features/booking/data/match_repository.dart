import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/booking_enums.dart';
import '../domain/booking_exceptions.dart';
import '../domain/match_slot.dart';
import '../domain/participation.dart';
import '../domain/pitch_schedule.dart';
import '../domain/player_profile.dart';
import '../domain/roster_engine.dart';
import 'firestore_mappers.dart';

/// Data access for the Core Booking Engine (sequence diagram SD-01:
/// `MatchRepository`).
///
/// **Concurrency model.** Every mutation runs inside
/// [FirebaseFirestore.runTransaction]. Firestore transactions are optimistic:
/// all documents read inside the transaction (including documents that do not
/// exist yet) become preconditions of the commit. If another student changes
/// the same slot between our read and our commit, the commit is rejected and
/// the handler is re-run on fresh data. Combined with the invariants enforced
/// by `firestore.rules`, two students tapping the last regular or substitute
/// spot at the same instant can never overfill a match — one gets the spot,
/// the other is retried and lands in the next available tier (or is told the
/// match is full).
class MatchRepository {
  MatchRepository(this._db, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  static const int _maxTransactionAttempts = 10;

  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection(FsPaths.matchSlots);

  DocumentReference<Map<String, dynamic>> _slotRef(String matchId) =>
      _slots.doc(matchId);

  DocumentReference<Map<String, dynamic>> _participantRef(
          String matchId, String uid) =>
      _slotRef(matchId).collection(FsPaths.participants).doc(uid);

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _db.collection(FsPaths.users).doc(uid);

  // ===========================================================================
  // Queries (real-time streams)
  // ===========================================================================

  /// All hourly slots of a pitch-local [day], in kickoff order.
  ///
  /// Slots nobody has booked yet are returned as virtual [MatchSlot]s so the
  /// calendar always shows the full day.
  Stream<List<MatchSlot>> watchDay(DateTime day) {
    final (start, end) = PitchSchedule.dayRange(day);
    final kickoffs = PitchSchedule.kickoffsFor(day);

    return _slots
        .where(SlotFields.startTime,
            isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where(SlotFields.startTime, isLessThan: Timestamp.fromDate(end))
        .snapshots()
        .map((snap) {
      final persisted = {
        for (final doc in snap.docs)
          doc.id: FirestoreMappers.slotFromDoc(doc),
      };
      return [
        for (final kickoff in kickoffs)
          persisted[MatchSlot.matchIdFor(kickoff)] ?? MatchSlot.virtual(kickoff),
      ];
    });
  }

  /// A single slot. Emits a virtual slot while nobody has booked it.
  Stream<MatchSlot> watchSlot(String matchId, DateTime startTime) =>
      _slotRef(matchId).snapshots().map((doc) => doc.exists
          ? FirestoreMappers.slotFromDoc(doc)
          : MatchSlot.virtual(startTime));

  /// Active roster (regulars first, then substitutes in queue order).
  /// Only readable by players registered for the match (Security Rules).
  Stream<List<Participation>> watchRoster(String matchId) => _slotRef(matchId)
          .collection(FsPaths.participants)
          .where(ParticipantFields.status,
              isEqualTo: ParticipationStatus.booked.wireName)
          .snapshots()
          .map((snap) {
        final list =
            snap.docs.map(FirestoreMappers.participationFromDoc).toList();
        list.sort((a, b) {
          if (a.playerType != b.playerType) {
            return a.isRegular ? -1 : 1;
          }
          final at = a.bookedAt ?? DateTime(9999);
          final bt = b.bookedAt ?? DateTime(9999);
          return at.compareTo(bt);
        });
        return list;
      });

  /// The signed-in player's upcoming / ongoing bookings, soonest first.
  /// Uses a collection-group query (see `firestore.indexes.json`).
  Stream<List<Participation>> watchMyActiveBookings(String uid) {
    final from = _clock().toUtc().subtract(const Duration(hours: 1));
    return _db
        .collectionGroup(FsPaths.participants)
        .where(ParticipantFields.userId, isEqualTo: uid)
        .where(ParticipantFields.status,
            isEqualTo: ParticipationStatus.booked.wireName)
        .where(ParticipantFields.matchStartTime,
            isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .orderBy(ParticipantFields.matchStartTime)
        .snapshots()
        .map((snap) =>
            snap.docs.map(FirestoreMappers.participationFromDoc).toList());
  }

  Stream<PlayerProfile?> watchProfile(String uid) =>
      _userRef(uid).snapshots().map(FirestoreMappers.profileFromDoc);

  // ===========================================================================
  // Commands (atomic transactions)
  // ===========================================================================

  /// Books the slot starting at [startTime] for [uid] (SD-01).
  ///
  /// Creates the slot document on the first booking. Returns whether the
  /// player became a regular or a substitute.
  Future<BookingOutcome> book({
    required String uid,
    required DateTime startTime,
  }) async {
    final start = startTime.toUtc();
    if (!PitchSchedule.isValidKickoff(start, _clock())) {
      throw const InvalidSlotException();
    }
    final matchId = MatchSlot.matchIdFor(start);

    return _guard(() => _db.runTransaction<BookingOutcome>(
          (tx) async {
            final now = _clock();

            // 1. Read user + match (all reads must happen before any write).
            final userSnap = await tx.get(_userRef(uid));
            final slotSnap = await tx.get(_slotRef(matchId));

            // 2. Validate & decide using the pure rules.
            final profile = FirestoreMappers.profileFromDoc(userSnap);
            RosterEngine.ensureEligible(profile, now);

            final current = slotSnap.exists
                ? FirestoreMappers.slotFromDoc(slotSnap)
                : MatchSlot.virtual(start);
            final outcome = RosterEngine.book(current, uid, now);

            // 3. Commit.
            if (slotSnap.exists) {
              tx.update(_slotRef(matchId),
                  FirestoreMappers.slotRosterUpdate(outcome.slot));
            } else {
              tx.set(_slotRef(matchId),
                  FirestoreMappers.slotCreateData(outcome.slot));
            }
            tx.set(
              _participantRef(matchId, uid),
              FirestoreMappers.participantBookedData(
                profile: profile!,
                slot: outcome.slot,
                playerType: outcome.playerType,
              ),
            );
            return outcome;
          },
          maxAttempts: _maxTransactionAttempts,
        ));
  }

  /// Cancels [uid]'s booking for [matchId] (AD-02). If a regular player
  /// cancels, the first substitute in the queue is promoted atomically.
  Future<CancellationOutcome> cancel({
    required String uid,
    required String matchId,
  }) {
    return _guard(() => _db.runTransaction<CancellationOutcome>(
          (tx) async {
            final now = _clock();

            final slotSnap = await tx.get(_slotRef(matchId));
            if (!slotSnap.exists) throw const NotBookedException();
            final current = FirestoreMappers.slotFromDoc(slotSnap);

            final outcome = RosterEngine.cancel(current, uid, now);

            tx.update(_slotRef(matchId),
                FirestoreMappers.slotRosterUpdate(outcome.slot));
            tx.update(_participantRef(matchId, uid),
                FirestoreMappers.participantCancelledUpdate());
            final promoted = outcome.promotedUid;
            if (promoted != null) {
              tx.update(_participantRef(matchId, promoted),
                  FirestoreMappers.participantPromotedUpdate());
            }
            return outcome;
          },
          maxAttempts: _maxTransactionAttempts,
        ));
  }

  /// Maps infrastructure errors to [BookingException]s; domain exceptions
  /// thrown inside the transaction pass through unchanged.
  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on BookingException {
      rethrow;
    } on FirebaseException catch (e) {
      throw BookingFailedException(switch (e.code) {
        'permission-denied' => 'request rejected by server rules',
        'aborted' => 'too many people booking at once',
        'unavailable' => 'you appear to be offline',
        _ => e.code,
      });
    }
  }
}
