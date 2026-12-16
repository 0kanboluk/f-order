import 'package:cloud_firestore/cloud_firestore.dart';

class DatabasePaths {
  final FirebaseFirestore db;
  DatabasePaths(this.db);
  DocumentReference<Map<String, dynamic>> user(String uid) => db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> match(String id) => db.collection('matches').doc(id);
  CollectionReference<Map<String, dynamic>> messages(String id) => match(id).collection('messages');
  DocumentReference<Map<String, dynamic>> admin(String uid) => db.collection('admins').doc(uid);
}
