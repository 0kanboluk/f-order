import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:unorm_dart/unorm_dart.dart' as unicode;

/// Validates user registration and login information
///
/// Returns an error message for invalid input or null for valid input
/// These checks do not replace server-side validation
class ProfileValidator {
  const ProfileValidator._();

  static String normalizeName(String name) =>
      unicode.nfkc(name).trim().replaceAll(RegExp(r'\s+'), ' ');

  // Stable Firebase Auth identifier only. No mailbox or recovery address.
  static String accountEmail(String fullName, String block, String room) {
    final name = normalizeName(fullName)
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase();
    final identity = jsonEncode([
      unicode.nfc(name),
      normalizeLocation(block),
      normalizeLocation(room),
    ]);
    final digest = sha256.convert(utf8.encode(identity));
    return '$digest@pin.forder.invalid';
  }

  static String normalizeLocation(String value) =>
      normalizeName(value).toUpperCase();

  /// Validates the user's full name
  static String? validateFullName(String? value) {
    final name = normalizeName(value ?? '');

    if (name.isEmpty) {
      return 'Full name is required';
    }
    if (!RegExp(r"^\p{L}[\p{L}\p{M} .’'-]*$", unicode: true).hasMatch(name)) {
      return 'Enter a valid full name';
    }
    if (name.length > 100) {
      return 'Full name is too long';
    }
    return null;
  }

  /// Normalizes user phone input (including Turkish 05xx / 5xx formats) to E.164
  static String normalizePhoneNumber(String raw) {
    final compact = raw.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (compact.isEmpty) return '';
    if (compact.startsWith('+')) return compact;
    if (RegExp(r'^05[0-9]{9}$').hasMatch(compact)) {
      return '+90${compact.substring(1)}';
    }
    if (RegExp(r'^5[0-9]{9}$').hasMatch(compact)) {
      return '+90$compact';
    }
    if (RegExp(r'^905[0-9]{9}$').hasMatch(compact)) {
      return '+$compact';
    }
    return compact;
  }

  /// Validates a phone number (accepts +90..., 05..., or 5... mobile numbers)
  static String? validatePhoneNumber(String? value) {
    final phone = normalizePhoneNumber(value ?? '');

    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(phone)) {
      return 'Enter a valid phone number (e.g. 0555 123 45 67 or +905551234567)';
    }
    return null;
  }

  /// Validates the dormitory block identifier
  static String? validateDormBlock(String? value) {
    final block = normalizeLocation(value ?? '');

    if (block.isEmpty || block.length > 100) {
      return 'Enter a valid dormitory block';
    }
    return null;
  }

  /// Validates the dormitory room number
  static String? validateRoomNumber(String? value) {
    final room = normalizeLocation(value ?? '');

    if (room.isEmpty || room.length > 100) {
      return 'Enter a valid room number';
    }
    return null;
  }

  /// Validates an email address if email authentication is used
  static String? validateEmail(String? value) {
    final email = normalizeLocation(value ?? '');

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Validates the six-digit PIN
  static String? validatePassword(String? value) {
    if (value == null || !RegExp(r'^[0-9]{6}$').hasMatch(value)) {
      return 'Enter exactly six digits';
    }
    return null;
  }

  /// Checks whether the password confirmation matches
  static String? validatePasswordConfirmation(String? value, String password) {
    if (value != password) {
      return 'PINs do not match';
    }
    return null;
  }
}
