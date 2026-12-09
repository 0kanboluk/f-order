import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../database/database_paths.dart';
import 'chat_validator.dart';
import 'message_model.dart';

class ChatService {
  final FirebaseAuth auth;
  final DatabasePaths paths;
  ChatService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : auth = auth ?? FirebaseAuth.instance, paths = DatabasePaths(firestore ?? FirebaseFirestore.instance);
  String get uid => auth.currentUser?.uid ?? (throw StateError('Sign in first.'));
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMatch(String id) => paths.match(id).snapshots(includeMetadataChanges: true);
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchProfile(String uid) => paths.user(uid).snapshots(includeMetadataChanges: true);
  bool allowed(Map<String, dynamic> match, Map<String, dynamic> profile, String userId, DateTime now) => chatAllowed(
    active: profile['active'] == true, uid: userId,
    regular: List<String>.from(match['regular'] as List), subs: List<String>.from(match['subs'] as List),
    end: (match['end'] as Timestamp).toDate(), now: now);
  Stream<List<ChatMessage>> watchMessages(String matchId) => paths.messages(matchId)
    .orderBy('createdAt', descending: true).limit(100).snapshots()
    .map((snapshot) => snapshot.docs.map(ChatMessage.fromSnapshot).toList(growable: false));
  Future<void> sendMessage(String matchId, String raw) async {
    final text = validateChatText(raw);
    final sender = uid;
    final match = (await paths.match(matchId).get(const GetOptions(source: Source.server))).data();
    final profile = (await paths.user(sender).get(const GetOptions(source: Source.server))).data();
    if (auth.currentUser?.uid != sender || match == null || profile == null || !allowed(match, profile, sender, DateTime.now())) {
      throw StateError('Chat is unavailable.');
    }
    await paths.messages(matchId).add({'uid': sender, 'name': profile['name'],
      'room': '${profile['block']}-${profile['room']}', 'text': text,
      'createdAt': FieldValue.serverTimestamp(), 'expiresAt': match['end']});
  }
}
