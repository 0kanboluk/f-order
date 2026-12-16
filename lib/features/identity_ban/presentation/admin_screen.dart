import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../application/identity_providers.dart';

/// Allows authorized administrators to manage accounts and bans
///
/// Administrative privileges must also be enforced by Firestore rules
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  /// Requests confirmation before modifying a user's account
  Future<void> _confirmAction(
    BuildContext context,
    String message,
    Future<void> Function() action,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm action'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await action();

      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Account updated')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to update account')),
        );
      }
    }
  }

  /// Builds the administrative user management interface
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admin = ref.watch(isAdminProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Administration')),
      body: admin.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Unable to verify permissions')),
        data: (allowed) {
          if (!allowed) {
            return const Center(child: Text('Access denied'));
          }

          final users = ref.watch(allUsersProvider);
          final repository = ref.watch(userRepositoryProvider);
          final now = ref.watch(nowProvider).asData?.value ?? DateTime.now();

          return users.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Center(child: Text('Unable to load users')),
            data: (list) => ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, index) {
                final user = list[index];

                return Card(
                  child: ListTile(
                    title: Text(user.fullName),
                    subtitle: Text(
                      '${user.dormBlock}-${user.roomNumber}\n'
                      'No-shows: ${user.noShowCount}\n'
                      'Status: ${user.isActive ? "Active" : "Inactive"}\n'
                      'Ban: ${user.isBanned(now) ? "Active" : "None"}',
                    ),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'toggle') {
                          await _confirmAction(
                            context,
                            'Change account activation status?',
                            () => repository.setAccountActive(
                              user.uid,
                              !user.isActive,
                            ),
                          );
                        } else if (action == 'revoke') {
                          await _confirmAction(
                            context,
                            'Revoke the current booking ban?',
                            () => repository.revokeBan(user.uid),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(
                            user.isActive ? 'Deactivate' : 'Activate',
                          ),
                        ),
                        if (user.isBanned(now))
                          const PopupMenuItem(
                            value: 'revoke',
                            child: Text('Revoke ban'),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
