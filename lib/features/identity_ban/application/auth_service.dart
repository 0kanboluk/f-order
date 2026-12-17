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

  /// Registers a new Firebase account and creates its user profile using phone + password
  Future<AppUser> register({
    required String password,
    required String fullName,
    required String phoneNumber,
    required String dormBlock,
    required String roomNumber,
  }) async {
    // Validate registration data before accessing Firebase
    final errors = [
      ProfileValidator.validatePassword(password),
      ProfileValidator.validateFullName(fullName),
      ProfileValidator.validatePhoneNumber(phoneNumber),
      ProfileValidator.validateDormBlock(dormBlock),
      ProfileValidator.validateRoomNumber(roomNumber),
    ].whereType<String>().toList();

    if (errors.isNotEmpty) {
      throw ArgumentError(errors.first);
    }

    final normalizedPhone = ProfileValidator.normalizePhoneNumber(phoneNumber);
    final authEmail = ProfileValidator.phoneToAuthEmail(normalizedPhone);

    // Create an authentication account using Firebase
    final credential = await _auth.createUserWithEmailAndPassword(
      email: authEmail,
      password: password,
    );

    final firebaseUser = credential.user;

    if (firebaseUser == null) {
      throw StateError('Account creation failed');
    }

    // Create the corresponding application domain entity
    final user = AppUser(
      uid: firebaseUser.uid,
      fullName: fullName.trim(),
      phoneNumber: normalizedPhone,
      dormBlock: dormBlock.trim().toUpperCase(),
      roomNumber: roomNumber.trim(),
    );

    // Store profile information separately from credentials
    await _userRepository.createUser(user);

    return user;
  }

  /// Authenticates an existing user with phone number and password
  Future<AppUser> login({
    required String phoneNumber,
    required String password,
  }) async {
    final phoneError = ProfileValidator.validatePhoneNumber(phoneNumber);
    if (phoneError != null) {
      throw ArgumentError(phoneError);
    }

    final authEmail = ProfileValidator.phoneToAuthEmail(phoneNumber);

    final credential = await _auth.signInWithEmailAndPassword(
      email: authEmail,
      password: password,
    );

    final firebaseUser = credential.user;

    if (firebaseUser == null) {
      throw StateError('Authentication failed');
    }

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
