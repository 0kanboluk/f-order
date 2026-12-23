import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/user_repository.dart';
import '../domain/app_user.dart';
import '../domain/profile_validator.dart';

/// Handles user registration, authentication and session management
class AuthService {
  final FirebaseAuth _auth;
  final UserRepository _userRepository;

  AuthService(this._auth, this._userRepository);

  /// Returns the currently authenticated Firebase user
  User? get currentUser => _auth.currentUser;

  /// Observes authentication state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<AppUser> register({
    required String password,
    required String fullName,
    required String phoneNumber,
    required String roomNumber,
  }) => _authenticate('registerPin', fullName, password, {
    'phoneNumber': ProfileValidator.normalizePhoneNumber(phoneNumber),
    'roomNumber': roomNumber.trim(),
  });

  Future<AppUser> login({required String fullName, required String password}) =>
      _authenticate('loginPin', fullName, password, const {});

  Future<AppUser> _authenticate(
    String endpoint,
    String name,
    String pin,
    Map<String, String> extra,
  ) async {
    final error =
        ProfileValidator.validateFullName(name) ??
        ProfileValidator.validatePassword(pin);
    if (error != null) throw ArgumentError(error);
    final functions = FirebaseFunctions.instanceFor(region: 'europe-west3');
    final result = await functions.httpsCallable(endpoint).call({
      'fullName': name.trim(),
      'password': pin,
      ...extra,
    });
    final token = result.data['token'] as String;
    final credential = await _auth.signInWithCustomToken(token);
    final firebaseUser = credential.user;
    if (firebaseUser == null) throw StateError('Authentication failed');

    // Retrieve the application profile after authentication
    try {
      final user = await _userRepository.getUser(firebaseUser.uid);

      if (user == null) {
        throw StateError('User profile not found');
      }

      if (!user.isActive) {
        throw StateError('This account has been deactivated');
      }

      return user;
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  /// Ends the current authentication session
  Future<void> logout() async {
    await _auth.signOut();
  }
}
