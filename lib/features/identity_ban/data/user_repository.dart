import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/app_user.dart';

/// Manages user profile persistence in Cloud Firestore
class UserRepository {
  final FirebaseFirestore _db;

  UserRepository(this._db);

  /// Returns a reference to the users collection
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// Converts a Firestore timestamp into a UTC DateTime
  DateTime? _toDate(Object? value) {
    return value is Timestamp ? value.toDate().toUtc() : null;
  }

  /// Converts a Firestore document into an AppUser domain entity
  AppUser? _fromDocument(DocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();

    if (data == null) return null;

    return AppUser(
      uid: document.id,
      fullName: data['fullName'] as String? ?? '',
      phoneNumber: data['phoneNumber'] as String? ?? '',
      dormBlock: data['dormBlock'] as String? ?? '',
      roomNumber: data['roomNumber'] as String? ?? '',
      isActive: data['isActive'] as bool? ?? false,
      banUntil: _toDate(data['banUntil']),
      noShowCount: (data['noShowCount'] as num?)?.toInt() ?? 0,
      createdAt: _toDate(data['createdAt']),
    );
  }

  /// Creates an initial profile for a newly authenticated user
  ///
  /// Existing profiles must not be overwritten during registration
  Future<void> createUser(AppUser user) async {
    final reference = _users.doc(user.uid);

    await _db.runTransaction((transaction) async {
      final existing = await transaction.get(reference);

      if (existing.exists) {
        throw StateError('User profile already exists');
      }

      transaction.set(reference, {
        'fullName': user.fullName,
        'phoneNumber': user.phoneNumber,
        'dormBlock': user.dormBlock,
        'roomNumber': user.roomNumber,
        'isActive': true,
        'banUntil': null,
        'banMatch': null,
        'noShowCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Retrieves a user profile by Firebase Authentication UID
  Future<AppUser?> getUser(String uid) async {
    final document = await _users.doc(uid).get();
    return _fromDocument(document);
  }

  /// Observes real-time changes to a user's profile
  Stream<AppUser?> watchUser(String uid) {
    return _users.doc(uid).snapshots().map(_fromDocument);
  }

  /// Observes all registered users for administrative purposes
  ///
  /// Access must be restricted by Firestore Security Rules
  Stream<List<AppUser>> watchAllUsers() {
    return _users.snapshots().map(
      (snapshot) =>
          snapshot.docs.map(_fromDocument).whereType<AppUser>().toList(),
    );
  }

  /// Updates the activation status of an account
  ///
  /// Only authorized administrators may perform this operation
  Future<void> setAccountActive(String uid, bool active) async {
    await _users.doc(uid).update({'isActive': active});
  }

  /// Revokes a user's current ban without resetting no-show history
  ///
  /// Only authorized administrators may perform this operation
  Future<void> revokeBan(String uid) async {
    await _users.doc(uid).update({'banUntil': null, 'banMatch': null});
  }
}
