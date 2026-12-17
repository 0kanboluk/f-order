import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_service.dart';

class ChatCleanupService {
  final ChatService chat;
  ChatCleanupService(this.chat);

  /// Streams ended match slots so an administrator can purge expired chats.
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchExpiredMatches(
    DateTime now,
  ) => chat.paths.matchSlots
      .where('endTime', isLessThanOrEqualTo: Timestamp.fromDate(now.toUtc()))
      .orderBy('endTime', descending: true)
      .limit(50)
      .snapshots()
      .map((snap) => snap.docs);

  Future<int> deleteExpiredMessages(String matchId) async {
    final role = await chat.paths
        .admin(chat.uid)
        .get(const GetOptions(source: Source.server));
    if (role.data()?['enabled'] != true) {
      throw StateError('Administrator only.');
    }
    final match =
        (await chat.paths
                .match(matchId)
                .get(const GetOptions(source: Source.server)))
            .data();
    if (match == null ||
        DateTime.now().isBefore((match['endTime'] as Timestamp).toDate())) {
      throw StateError('Match has not ended.');
    }
    var count = 0;
    while (true) {
      final page = await chat.paths
          .messages(matchId)
          .limit(200)
          .get(const GetOptions(source: Source.server));
      if (page.docs.isEmpty) return count;
      final batch = chat.paths.db.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      count += page.docs.length;
    }
  }
}
