import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../database/database_paths.dart';
import 'chat_validator.dart';
import 'message_model.dart';

class ChatService {
  final FirebaseAuth? _auth;
  final DatabasePaths? _paths;
  final DateTime Function() _clock;

  ChatService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
  }) : _auth = auth,
       _paths = firestore == null ? null : DatabasePaths(firestore),
       _clock = clock ?? DateTime.now;

  FirebaseAuth get auth => _auth ?? FirebaseAuth.instance;
  DatabasePaths get paths => _paths ?? DatabasePaths(FirebaseFirestore.instance);

  String get uid =>
      auth.currentUser?.uid ?? (throw StateError('Sign in first.'));

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchMatch(String id) =>
      paths.match(id).snapshots(includeMetadataChanges: true);

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchProfile(String uid) =>
      paths.user(uid).snapshots(includeMetadataChanges: true);

  bool allowed(
    Map<String, dynamic> match,
    Map<String, dynamic> profile,
    String userId,
    DateTime now,
  ) {
    final endTs = match['endTime'];
    if (endTs is! Timestamp) return false;
    return chatAllowed(
      active: profile['isActive'] == true,
      uid: userId,
      regular: List<String>.from(
        (match['regularPlayerIds'] as List?) ?? const [],
      ),
      subs: List<String>.from(
        (match['substitutePlayerIds'] as List?) ?? const [],
      ),
      end: endTs.toDate(),
      now: now,
    );
  }

  Stream<List<ChatMessage>> watchMessages(String matchId) => paths
      .messages(matchId)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs.map(ChatMessage.fromSnapshot).toList(growable: false),
      );

  Future<void> sendMessage(String matchId, String raw) async {
    final text = validateChatText(raw);
    final sender = uid;
    final match =
        (await paths.match(matchId).get(const GetOptions(source: Source.server)))
            .data();
    final profile =
        (await paths.user(sender).get(const GetOptions(source: Source.server)))
            .data();
    if (auth.currentUser?.uid != sender ||
        match == null ||
        profile == null ||
        !allowed(match, profile, sender, _clock())) {
      throw StateError('Chat is unavailable.');
    }
    await paths.messages(matchId).add({
      'uid': sender,
      'name': profile['fullName'],
      'room': '${profile['dormBlock']}-${profile['roomNumber']}',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': match['endTime'],
    });
  }
}
