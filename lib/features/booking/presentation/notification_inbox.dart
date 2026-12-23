import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import 'booking_format.dart';

final _inboxProvider = StreamProvider.autoDispose.family<
    QuerySnapshot<Map<String, dynamic>>, String>((ref, uid) {
  return ref.watch(firestoreProvider)
      .collection('users/$uid/notifications')
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots();
});

class NotificationInbox extends ConsumerWidget {
  const NotificationInbox({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authUidProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Recent notifications')),
      body: uid == null
          ? const Center(child: Text('Sign in to view notifications.'))
          : ref.watch(_inboxProvider(uid)).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Center(
                child: Text('Could not load notifications.'),
              ),
              data: (snapshot) {
                if (snapshot.docs.isEmpty) {
                  return const Center(child: Text('No notifications yet.'));
                }
                return ListView.builder(
                  itemCount: snapshot.docs.length,
                  itemBuilder: (context, index) {
                    final doc = snapshot.docs[index];
                    final data = doc.data();
                    final start = data['matchStartTime'];
                    final unread = data['readAt'] == null;
                    return ListTile(
                      title: Text(data['type'] == 'SUBSTITUTE_PROMOTED'
                          ? 'You moved to the regular squad'
                          : 'Match update'),
                      subtitle: start is Timestamp
                          ? Text(BookingFormat.dateTime(start.toDate()))
                          : null,
                      trailing: unread
                          ? IconButton(
                              tooltip: 'Mark as read',
                              icon: const Icon(Icons.done),
                              onPressed: () async {
                                try {
                                  await doc.reference.update({
                                    'readAt': FieldValue.serverTimestamp(),
                                  });
                                } on FirebaseException {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Could not mark as read.'),
                                    ),
                                  );
                                }
                              },
                            )
                          : null,
                    );
                  },
                );
              },
            ),
    );
  }
}
