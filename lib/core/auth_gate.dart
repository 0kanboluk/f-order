import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/booking/presentation/booking_calendar_screen.dart';
import '../features/identity_ban/application/identity_providers.dart';
import '../features/identity_ban/presentation/login_screen.dart';
import 'providers.dart';
import 'push/push_token_registrar.dart';

/// Routes users according to their authentication and profile status
///
/// Access to the booking dashboard requires an authenticated
/// active user with a complete application profile
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authUidProvider);

    return auth.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) =>
          const Scaffold(body: Center(child: Text('Authentication error'))),
      data: (uid) {
        if (uid == null) {
          return const LoginScreen();
        }

        final profile = ref.watch(currentAppUserProvider);

        return profile.when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const _AccountStatusScreen(
            message: 'Unable to load your profile.',
          ),
          data: (user) {
            // Authentication can finish before profile creation
            if (user == null || !user.isComplete) {
              return const _AccountStatusScreen(
                message: 'Your profile is incomplete.',
              );
            }

            // Deactivated users cannot access the booking dashboard
            if (!user.isActive) {
              return const _AccountStatusScreen(
                message: 'Your account has been deactivated.',
              );
            }

            // Preserve the existing booking notification integration
            ref.watch(pushTokenRegistrarProvider);

            return const BookingCalendarScreen();
          },
        );
      },
    );
  }
}

/// Displays an account restriction and provides a sign-out option
class _AccountStatusScreen extends ConsumerWidget {
  final String message;

  const _AccountStatusScreen({required this.message});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Account status')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.info_outline, size: 48),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () async {
                  await ref.read(authServiceProvider).logout();
                },
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
