import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/user_repository.dart';
import '../domain/app_user.dart';
import 'auth_service.dart';
import '../data/report_repository.dart';
import 'report_service.dart';

/// Provides the shared user repository
final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref.watch(firestoreProvider));
});

/// Provides the authentication service
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    ref.watch(firebaseAuthProvider),
    ref.watch(userRepositoryProvider),
  );
});

/// Observes the profile of the currently authenticated user
final currentAppUserProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(authUidProvider).asData?.value;

  if (uid == null) {
    return Stream<AppUser?>.value(null);
  }

  return ref.watch(userRepositoryProvider).watchUser(uid);
});

/// Observes all user profiles for the administrative interface
///
/// Firestore Security Rules must restrict access to administrators
final allUsersProvider = StreamProvider<List<AppUser>>((ref) {
  return ref.watch(userRepositoryProvider).watchAllUsers();
});

/// Observes whether the authenticated user has administrative privileges
final isAdminProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(authUidProvider).asData?.value;

  if (uid == null) {
    return Stream<bool>.value(false);
  }

  return ref
      .watch(firestoreProvider)
      .collection('admins')
      .doc(uid)
      .snapshots()
      .map((document) => document.data()?['enabled'] == true);
});

/// Provides the Firestore repository for no-show reports
final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return ReportRepository(
    ref.watch(firestoreProvider),
    clock: ref.watch(clockProvider),
  );
});

/// Provides the authenticated reporting service
final reportServiceProvider = Provider<ReportService>((ref) {
  return ReportService(
    ref.watch(firebaseAuthProvider),
    ref.watch(reportRepositoryProvider),
  );
});
