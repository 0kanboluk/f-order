import 'package:forder/core/language.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../booking/presentation/booking_format.dart';
import '../../realtime_chat/chat_cleanup_service.dart';
import '../../realtime_chat/chat_service.dart';
import '../application/identity_providers.dart';

/// Allows authorized administrators to manage accounts, bans, and expired chats
///
/// Administrative privileges must also be enforced by Firestore rules
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  /// Requests confirmation before modifying a user's account
  Future<void> _confirmAction(
    BuildContext context,
    String message,
    Future<void> Function() action, {
    String successMessage = 'Account updated',
    String errorMessage = 'Unable to update account',
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.words.confirmAction),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.words.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.words.confirm),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await action();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.words.pick(successMessage, 'Hesap güncellendi'),
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.words.pick(errorMessage, 'Hesap güncellenemedi'),
            ),
          ),
        );
      }
    }
  }

  /// Builds the administrative user management and chat cleanup interface
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admin = ref.watch(isAdminProvider);

    return admin.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(context.words.admin)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: Text(context.words.admin)),
        body: Center(child: Text(context.words.permissions)),
      ),
      data: (allowed) {
        if (!allowed) {
          return Scaffold(
            appBar: AppBar(title: Text(context.words.admin)),
            body: Center(child: Text(context.words.denied)),
          );
        }

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(context.words.admin),
              bottom: TabBar(
                tabs: [
                  Tab(
                    icon: const Icon(Icons.people_outline),
                    text: context.words.users,
                  ),
                  Tab(
                    icon: const Icon(Icons.cleaning_services_outlined),
                    text: context.words.cleanup,
                  ),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _UsersTab(onConfirm: _confirmAction),
                const _ChatCleanupTab(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UsersTab extends ConsumerWidget {
  const _UsersTab({required this.onConfirm});

  final Future<void> Function(
    BuildContext context,
    String message,
    Future<void> Function() action, {
    String successMessage,
    String errorMessage,
  })
  onConfirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(allUsersProvider);
    final repository = ref.watch(userRepositoryProvider);
    final now = ref.watch(nowProvider).asData?.value ?? DateTime.now();

    return users.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(child: Text(context.words.loadUsers)),
      data: (list) => ListView.builder(
        itemCount: list.length,
        itemBuilder: (context, index) {
          final user = list[index];

          return Card(
            child: ListTile(
              title: Text(user.fullName),
              subtitle: Text(
                '${user.roomNumber}\n'
                '${context.words.pick("No-shows", "Katılmadığı maçlar")}: ${user.noShowCount}\n'
                '${context.words.pick("Status", "Durum")}: ${user.isActive ? context.words.active : context.words.deactivated}\n'
                '${context.words.pick("Ban", "Yasak")}: ${user.isBanned(now) ? context.words.active : context.words.pick("None", "Yok")}',
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'toggle') {
                    await onConfirm(
                      context,
                      context.words.toggleAccount,
                      () =>
                          repository.setAccountActive(user.uid, !user.isActive),
                    );
                  } else if (action == 'revoke') {
                    await onConfirm(
                      context,
                      context.words.revokeQuestion,
                      () => repository.revokeBan(user.uid),
                    );
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(
                      user.isActive
                          ? context.words.deactivate
                          : context.words.activate,
                    ),
                  ),
                  if (user.isBanned(now))
                    PopupMenuItem(
                      value: 'revoke',
                      child: Text(context.words.revoke),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChatCleanupTab extends ConsumerWidget {
  const _ChatCleanupTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatService = ChatService(
      auth: ref.watch(firebaseAuthProvider),
      firestore: ref.watch(firestoreProvider),
      clock: ref.watch(clockProvider),
    );
    final cleanup = ChatCleanupService(chatService);
    final now = ref.watch(nowProvider).asData?.value ?? DateTime.now();

    return StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
      stream: cleanup.watchExpiredMatches(now),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text(context.words.loadEnded));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!;
        if (docs.isEmpty) {
          return Center(child: Text(context.words.noEnded));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data();
            final start = (data['startTime'] as Timestamp?)?.toDate().toUtc();
            final end = (data['endTime'] as Timestamp?)?.toDate().toUtc();
            final title = start != null && end != null
                ? '${BookingFormat.dateTime(context.words.code, start)} – ${BookingFormat.time(end)}'
                : doc.id;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.forum_outlined),
                title: Text(title),
                subtitle: Text(doc.id),
                trailing: FilledButton.tonal(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final words = context.words;
                    try {
                      final deleted = await cleanup.deleteExpiredMessages(
                        doc.id,
                      );
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            deleted == 0
                                ? words.noExpired
                                : words.pick(
                                    'Deleted $deleted expired message(s).',
                                    'Süresi dolan $deleted mesaj silindi.',
                                  ),
                          ),
                        ),
                      );
                    } catch (e) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            words.pick(
                              'Cleanup failed.',
                              'Temizlik başarısız oldu.',
                            ),
                          ),
                        ),
                      );
                    }
                  },
                  child: Text(context.words.purge),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
