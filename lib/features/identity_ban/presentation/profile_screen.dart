import 'package:forder/core/language.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../application/identity_providers.dart';
import 'admin_screen.dart';

/// Displays personal information, account status and no-show statistics
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Builds the profile using real-time user data
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentAppUserProvider);
    final now = ref.watch(nowProvider).asData?.value ?? DateTime.now();
    final isAdmin = ref.watch(isAdminProvider).asData?.value ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(context.words.profile)),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(context.words.loadProfile)),
        data: (user) {
          if (user == null) {
            return Center(child: Text(context.words.missingProfile));
          }

          final banned = user.isBanned(now);
          final remaining = user.remainingBan(now);

          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Icon(Icons.account_circle, size: 80),
              const SizedBox(height: 16),
              Text(
                user.fullName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              ListTile(
                leading: const Icon(Icons.phone),
                title: Text(context.words.phone),
                subtitle: Text(user.phoneNumber),
              ),
              ListTile(
                leading: const Icon(Icons.home),
                title: Text(context.words.dorm),
                subtitle: Text('${user.dormBlock} - ${user.roomNumber}'),
              ),
              ListTile(
                leading: const Icon(Icons.verified_user),
                title: Text(context.words.status),
                subtitle: Text(
                  user.isActive
                      ? context.words.active
                      : context.words.deactivated,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.warning_amber),
                title: Text(context.words.noShows),
                subtitle: Text('${user.noShowCount}'),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Icon(
                        banned ? Icons.block : Icons.check_circle,
                        color: banned ? Colors.red : Colors.green,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
                      Text(banned ? context.words.ban : context.words.noBan),
                      if (banned)
                        Text(
                          context.words.pick(
                            '${remaining.inDays} days, ${remaining.inHours % 24} hours, ${remaining.inMinutes % 60} minutes remaining',
                            'Kalan süre: ${remaining.inDays} gün, ${remaining.inHours % 24} saat, ${remaining.inMinutes % 60} dakika',
                          ),
                        ),
                      Text(
                        user.canBook(now)
                            ? context.words.eligible
                            : context.words.restricted,
                      ),
                    ],
                  ),
                ),
              ),
              if (isAdmin)
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AdminScreen()),
                  ),
                  child: Text(context.words.admin),
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () async {
                  await ref.read(authServiceProvider).logout();

                  if (context.mounted) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
                child: Text(context.words.logout),
              ),
            ],
          );
        },
      ),
    );
  }
}
