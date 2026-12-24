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
      appBar: AppBar(title: const Text('My profile')),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Unable to load profile')),
        data: (user) {
          if (user == null) {
            return const Center(child: Text('Profile not found'));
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
                title: const Text('Phone number'),
                subtitle: Text(user.phoneNumber),
              ),
              ListTile(
                leading: const Icon(Icons.home),
                title: const Text('Dormitory'),
                subtitle: Text('${user.dormBlock} - ${user.roomNumber}'),
              ),
              ListTile(
                leading: const Icon(Icons.verified_user),
                title: const Text('Account status'),
                subtitle: Text(user.isActive ? 'Active' : 'Deactivated'),
              ),
              ListTile(
                leading: const Icon(Icons.warning_amber),
                title: const Text('Confirmed no-show incidents'),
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
                      Text(banned ? 'Active booking ban' : 'No active ban'),
                      if (banned)
                        Text(
                          '${remaining.inDays} days, '
                          '${remaining.inHours % 24} hours, '
                          '${remaining.inMinutes % 60} minutes remaining',
                        ),
                      Text(
                        user.canBook(now)
                            ? 'Eligible for booking'
                            : 'Booking restricted',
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
                  child: const Text('Administration'),
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () async {
                  await ref.read(authServiceProvider).logout();

                  if (context.mounted) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
                child: const Text('Sign out'),
              ),
            ],
          );
        },
      ),
    );
  }
}
