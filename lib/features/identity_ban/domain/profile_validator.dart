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

  /// Validates a phone number in international format
  static String? validatePhoneNumber(String? value) {
    final phone = value?.trim() ?? '';

    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(phone)) {
      return 'Enter a valid international phone number';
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
