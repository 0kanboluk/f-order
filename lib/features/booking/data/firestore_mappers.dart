import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/booking_enums.dart';
import '../domain/match_slot.dart';
import '../domain/participation.dart';
import '../domain/player_profile.dart';

/// Firestore collection / field names used by the booking engine.
///
/// Schema
/// ```
/// users/{uid}                                   (owned by Identity module)
///   fullName, phoneNumber, dormBlock, roomNumber, isActive, banUntil
///
/// match_slots/{matchId}                         matchId = "slot_<epochMillis>"
///   matchId, startTime, endTime,
///   regularCapacity (14), substituteCapacity (2),
///   regularPlayerIds [uid...], substitutePlayerIds [uid...] (FIFO),
///   createdAt, updatedAt
///
/// match_slots/{matchId}/participants/{uid}
///   userId, matchId, matchStartTime, playerType, status,
///   fullName, phoneNumber, dormBlock, roomNumber,
///   bookedAt, cancelledAt, promotedAt
/// ```
class FsPaths {
  const FsPaths._();

  static const users = 'users';
  static const matchSlots = 'match_slots';
  static const participants = 'participants';
}

class SlotFields {
  const SlotFields._();

  static const matchId = 'matchId';
  static const startTime = 'startTime';
  static const endTime = 'endTime';
  static const regularCapacity = 'regularCapacity';
  static const substituteCapacity = 'substituteCapacity';
  static const regularPlayerIds = 'regularPlayerIds';
  static const substitutePlayerIds = 'substitutePlayerIds';
  static const createdAt = 'createdAt';
  static const updatedAt = 'updatedAt';
}

class ParticipantFields {
  const ParticipantFields._();

  static const userId = 'userId';
  static const matchId = 'matchId';
  static const matchStartTime = 'matchStartTime';
  static const playerType = 'playerType';
  static const status = 'status';
  static const fullName = 'fullName';
  static const phoneNumber = 'phoneNumber';
  static const dormBlock = 'dormBlock';
  static const roomNumber = 'roomNumber';
  static const bookedAt = 'bookedAt';
  static const cancelledAt = 'cancelledAt';
  static const promotedAt = 'promotedAt';
}

DateTime? _date(Object? value) =>
    value is Timestamp ? value.toDate().toUtc() : null;

List<String> _ids(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];

class FirestoreMappers {
  const FirestoreMappers._();

  // --- MatchSlot -------------------------------------------------------------

  static MatchSlot slotFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return MatchSlot(
      matchId: doc.id,
      startTime: _date(d[SlotFields.startTime])!,
      endTime: _date(d[SlotFields.endTime])!,
      regularPlayerIds: _ids(d[SlotFields.regularPlayerIds]),
      substitutePlayerIds: _ids(d[SlotFields.substitutePlayerIds]),
      regularCapacity: (d[SlotFields.regularCapacity] as num?)?.toInt() ?? 14,
      substituteCapacity:
          (d[SlotFields.substituteCapacity] as num?)?.toInt() ?? 2,
      isPersisted: true,
    );
  }

  /// Full document for the first booking of a slot.
  static Map<String, dynamic> slotCreateData(MatchSlot slot) => {
        SlotFields.matchId: slot.matchId,
        SlotFields.startTime: Timestamp.fromDate(slot.startTime),
        SlotFields.endTime: Timestamp.fromDate(slot.endTime),
        SlotFields.regularCapacity: slot.regularCapacity,
        SlotFields.substituteCapacity: slot.substituteCapacity,
        SlotFields.regularPlayerIds: slot.regularPlayerIds,
        SlotFields.substitutePlayerIds: slot.substitutePlayerIds,
        SlotFields.createdAt: FieldValue.serverTimestamp(),
        SlotFields.updatedAt: FieldValue.serverTimestamp(),
      };

  /// Partial update after a booking / cancellation on an existing slot.
  static Map<String, dynamic> slotRosterUpdate(MatchSlot slot) => {
        SlotFields.regularPlayerIds: slot.regularPlayerIds,
        SlotFields.substitutePlayerIds: slot.substitutePlayerIds,
        SlotFields.updatedAt: FieldValue.serverTimestamp(),
      };

  // --- PlayerProfile ---------------------------------------------------------

  static PlayerProfile? profileFromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    if (d == null) return null;
    return PlayerProfile(
      uid: doc.id,
      fullName: (d['fullName'] as String?) ?? '',
      phoneNumber: (d['phoneNumber'] as String?) ?? '',
      dormBlock: (d['dormBlock'] as String?) ?? '',
      roomNumber: (d['roomNumber'] as String?) ?? '',
      isActive: (d['isActive'] as bool?) ?? true,
      banUntil: _date(d['banUntil']),
    );
  }

  // --- Participation ---------------------------------------------------------

  static Participation participationFromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return Participation(
      userId: d[ParticipantFields.userId] as String,
      matchId: d[ParticipantFields.matchId] as String,
      matchStartTime: _date(d[ParticipantFields.matchStartTime])!,
      playerType: PlayerType.fromWire(d[ParticipantFields.playerType] as String),
      status: ParticipationStatus.fromWire(d[ParticipantFields.status] as String),
      fullName: (d[ParticipantFields.fullName] as String?) ?? '',
      phoneNumber: (d[ParticipantFields.phoneNumber] as String?) ?? '',
      dormBlock: (d[ParticipantFields.dormBlock] as String?) ?? '',
      roomNumber: (d[ParticipantFields.roomNumber] as String?) ?? '',
      bookedAt: _date(d[ParticipantFields.bookedAt]),
      cancelledAt: _date(d[ParticipantFields.cancelledAt]),
      promotedAt: _date(d[ParticipantFields.promotedAt]),
    );
  }

  /// Participation document written when a player (re)books a slot.
  static Map<String, dynamic> participantBookedData({
    required PlayerProfile profile,
    required MatchSlot slot,
    required PlayerType playerType,
  }) =>
      {
        ParticipantFields.userId: profile.uid,
        ParticipantFields.matchId: slot.matchId,
        ParticipantFields.matchStartTime: Timestamp.fromDate(slot.startTime),
        ParticipantFields.playerType: playerType.wireName,
        ParticipantFields.status: ParticipationStatus.booked.wireName,
        ParticipantFields.fullName: profile.fullName,
        ParticipantFields.phoneNumber: profile.phoneNumber,
        ParticipantFields.dormBlock: profile.dormBlock,
        ParticipantFields.roomNumber: profile.roomNumber,
        ParticipantFields.bookedAt: FieldValue.serverTimestamp(),
        ParticipantFields.cancelledAt: null,
        ParticipantFields.promotedAt: null,
      };

  static Map<String, dynamic> participantCancelledUpdate() => {
        ParticipantFields.status: ParticipationStatus.cancelled.wireName,
        ParticipantFields.cancelledAt: FieldValue.serverTimestamp(),
      };

  static Map<String, dynamic> participantPromotedUpdate() => {
        ParticipantFields.playerType: PlayerType.regular.wireName,
        ParticipantFields.promotedAt: FieldValue.serverTimestamp(),
      };
}
