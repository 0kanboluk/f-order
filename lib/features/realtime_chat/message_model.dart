import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id, uid, name, text;
  final DateTime? createdAt;
  final DateTime expiresAt;
  const ChatMessage({
    required this.id,
    required this.uid,
    required this.name,
    required this.text,
    required this.createdAt,
    required this.expiresAt,
  });
  factory ChatMessage.fromSnapshot(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final m = doc.data();
    return ChatMessage(
      id: doc.id,
      uid: m['uid'] as String,
      name: m['name'] as String,
      text: m['text'] as String,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      expiresAt: (m['expiresAt'] as Timestamp).toDate(),
    );
  }
}
