import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/identity_providers.dart';
import '../domain/profile_validator.dart';

/// Collects and validates new user registration information
class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _block = TextEditingController();
  final _room = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  bool _busy = false;
  String? _error;

  /// Releases all registration form controllers
  @override
  void dispose() {
    for (final controller in [
      _name,
      _phone,
      _block,
      _room,
      _password,
      _confirmation,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  /// Creates the authentication account and its application profile
  Future<void> _register() async {
    if (_busy || !_formKey.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref
          .read(authServiceProvider)
          .register(
            password: _password.text,
            fullName: _name.text,
            phoneNumber: _phone.text,
            dormBlock: _block.text,
            roomNumber: _room.text,
          );

      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error =
              error is StateError ||
                  (error is FirebaseAuthException &&
                      [
                        'email-already-in-use',
                        'invalid-credential',
                        'wrong-password',
                      ].contains(error.code))
              ? 'This name, block and room are already registered. Try signing in.'
              : error is FirebaseException
              ? 'Registration failed (${error.plugin}/${error.code}). Please retry.'
              : 'Registration failed (${error.runtimeType}). Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Builds a validated registration input field
  Widget _field({
    required TextEditingController controller,
    required String label,
    required String? Function(String?) validator,
    String? hintText,
    TextInputType? keyboardType,
    bool obscureText = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label, hintText: hintText),
        validator: validator,
        keyboardType: keyboardType,
        obscureText: obscureText,
        enabled: !_busy,
      ),
    );
  }

  /// Builds the complete registration form
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create account')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _field(
                    controller: _name,
                    label: 'Full name',
                    validator: ProfileValidator.validateFullName,
                  ),
                  _field(
                    controller: _phone,
                    label: 'Phone number',
                    hintText: '0555 123 45 67',
                    validator: ProfileValidator.validatePhoneNumber,
                    keyboardType: TextInputType.phone,
                  ),
                  _field(
                    controller: _block,
                    label: 'Dormitory block',
                    hintText: 'e.g. A',
                    validator: ProfileValidator.validateDormBlock,
                  ),
                  _field(
                    controller: _room,
                    label: 'Room number',
                    hintText: 'e.g. 813',
                    validator: ProfileValidator.validateRoomNumber,
                  ),
                  _field(
                    controller: _password,
                    label: '6-digit PIN',
                    keyboardType: TextInputType.number,
                    validator: ProfileValidator.validatePassword,
                    obscureText: true,
                  ),
                  _field(
                    controller: _confirmation,
                    label: 'Confirm PIN',
                    keyboardType: TextInputType.number,
                    validator: (value) =>
                        ProfileValidator.validatePasswordConfirmation(
                          value,
                          _password.text,
                        ),
                    obscureText: true,
                  ),
                  if (_error != null) ...[
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 12),
                  ],
                  FilledButton(
                    onPressed: _busy ? null : _register,
                    child: Text(_busy ? 'Creating account...' : 'Register'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
