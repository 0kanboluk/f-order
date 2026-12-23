import 'package:cloud_firestore/cloud_firestore.dart';

class DatabasePaths {
  final FirebaseFirestore db;
  DatabasePaths(this.db);
  CollectionReference<Map<String, dynamic>> get matchSlots =>
      db.collection('match_slots');
  DocumentReference<Map<String, dynamic>> user(String uid) =>
      db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> match(String id) =>
      matchSlots.doc(id);
  CollectionReference<Map<String, dynamic>> messages(String id) =>
      match(id).collection('chatMessages');
  DocumentReference<Map<String, dynamic>> admin(String uid) =>
      db.collection('admins').doc(uid);
}
