/// Validates user registration and login information
///
/// Returns an error message for invalid input or null for valid input
/// These checks do not replace server-side validation
class ProfileValidator {
  const ProfileValidator._();

  /// Validates the user's full name
  static String? validateFullName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Full name is required';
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

  /// Derives the internal Firebase Auth email identifier for a validated phone number
  static String phoneToAuthEmail(String rawPhone) {
    final normalized = normalizePhoneNumber(rawPhone);
    final digits = normalized.startsWith('+')
        ? normalized.substring(1)
        : normalized;
    return '$digits@phone.forder.app';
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
    final block = value?.trim() ?? '';

    if (block.isEmpty || block.length > 100) {
      return 'Enter a valid dormitory block';
    }
    return null;
  }

  /// Validates the dormitory room number
  static String? validateRoomNumber(String? value) {
    final room = value?.trim() ?? '';

    if (room.isEmpty || room.length > 100) {
      return 'Enter a valid room number';
    }
    return null;
  }

  /// Validates an email address if email authentication is used
  static String? validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Validates the minimum password length
  static String? validatePassword(String? value) {
    if (value == null || value.length < 6) {
      return 'Password must contain at least 6 characters';
    }
    return null;
  }

  /// Checks whether the password confirmation matches
  static String? validatePasswordConfirmation(String? value, String password) {
    if (value != password) {
      return 'Passwords do not match';
    }
    return null;
  }
}
