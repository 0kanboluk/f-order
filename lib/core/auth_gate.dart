import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/booking/presentation/booking_calendar_screen.dart';
import 'dev_sign_in_screen.dart';
import 'providers.dart';
import 'push/push_token_registrar.dart';

/// Routes between the sign-in flow and the booking dashboard (AD-01).
///
/// Registration / phone-OTP sign-in is owned by the Identity, Trust & Ban
/// module. Until it is merged, debug builds show a temporary developer
/// sign-in so the booking engine can be exercised end-to-end.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authUidProvider);

    return auth.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Auth error: $e'))),
      data: (uid) {
        if (uid == null) {
          return kDebugMode
              ? const DevSignInScreen()
              : const _SignedOutPlaceholder();
        }
        // Keep the FCM token registered while signed in (promotion alerts).
        ref.watch(pushTokenRegistrarProvider);
        return const BookingCalendarScreen();
      },
    );
  }
}

class _SignedOutPlaceholder extends StatelessWidget {
  const _SignedOutPlaceholder();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Sign-in is provided by the Identity module.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
}
