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
    required String dormBlock,
    required String phoneNumber,
    required String roomNumber,
  }) async {
    final email = _account(fullName, dormBlock, roomNumber, password);
    final error = ProfileValidator.validatePhoneNumber(phoneNumber);
    if (error != null) throw ArgumentError(error);

    UserCredential credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') rethrow;
      // Resume registration only with the original credentials. The transaction
      // refuses to overwrite an existing profile, including a banned account.
      credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    }
    final uid = credential.user!.uid;
    try {
      return await _userRepository.createProfile(
        AppUser(
          uid: uid,
          fullName: ProfileValidator.normalizeName(fullName),
          phoneNumber: ProfileValidator.normalizePhoneNumber(phoneNumber),
          dormBlock: ProfileValidator.normalizeLocation(dormBlock),
          roomNumber: ProfileValidator.normalizeLocation(roomNumber),
        ),
      );
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  String _account(String name, String block, String room, String pin) {
    final error =
        ProfileValidator.validateFullName(name) ??
        ProfileValidator.validateDormBlock(block) ??
        ProfileValidator.validateRoomNumber(room) ??
        ProfileValidator.validatePassword(pin);
    if (error != null) throw ArgumentError(error);
    return ProfileValidator.accountEmail(name, block, room);
  }

  Future<AppUser> login({
    required String fullName,
    required String dormBlock,
    required String roomNumber,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: _account(fullName, dormBlock, roomNumber, password),
      password: password,
    );
    final firebaseUser = credential.user!;
    // Retrieve the application profile after authentication
    try {
      final user = await _userRepository.getUser(firebaseUser.uid);

      if (user == null) {
        throw StateError('User profile not found');
      }

      if (ProfileValidator.accountEmail(
            user.fullName,
            user.dormBlock,
            user.roomNumber,
          ) !=
          firebaseUser.email) {
        throw StateError('Profile does not match this account');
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
