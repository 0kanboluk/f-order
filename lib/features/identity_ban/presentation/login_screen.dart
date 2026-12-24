import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/identity_providers.dart';
import '../domain/profile_validator.dart';
import 'registration_screen.dart';

/// Provides the authentication interface for registered users
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _block = TextEditingController();
  final _room = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  /// Releases resources associated with the input fields
  @override
  void dispose() {
    _name.dispose();
    _block.dispose();
    _room.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Validates credentials and authenticates the user
  Future<void> _login() async {
    if (_busy || !_formKey.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref
          .read(authServiceProvider)
          .login(
            fullName: _name.text,
            dormBlock: _block.text,
            roomNumber: _room.text,
            password: _password.text,
          );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is FirebaseException
              ? 'Login failed (${error.code}). Check your name, block, room and PIN.'
              : 'Check your registration and account status.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Shows dorm admin help for forgotten PINs
  Future<void> _showPasswordHelp() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Forgot PIN?'),
        content: const Text(
          'Contact dorm management or the pitch administrator to reset your account access.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Builds the login form and registration navigation
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('F-order')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Icon(Icons.sports_soccer, size: 72),
                  const SizedBox(height: 24),
                  Text(
                    'Welcome to F-order',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sign in with your full name, block, room and PIN',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  TextFormField(
                    controller: _name,
                    keyboardType: TextInputType.name,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: ProfileValidator.validateFullName,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _block,
                    decoration: const InputDecoration(
                      labelText: 'Dormitory block',
                    ),
                    validator: ProfileValidator.validateDormBlock,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _room,
                    decoration: const InputDecoration(labelText: 'Room number'),
                    validator: ProfileValidator.validateRoomNumber,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    keyboardType: TextInputType.number,
                    obscureText: _hidePassword,
                    decoration: InputDecoration(
                      labelText: '6-digit PIN',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                        onPressed: () {
                          setState(() => _hidePassword = !_hidePassword);
                        },
                      ),
                    ),
                    validator: ProfileValidator.validatePassword,
                  ),
                  const SizedBox(height: 24),
                  if (_error != null) ...[
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 12),
                  ],
                  FilledButton(
                    onPressed: _busy ? null : _login,
                    child: Text(_busy ? 'Please wait...' : 'Sign in'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _showPasswordHelp,
                    child: const Text('Forgot PIN?'),
                  ),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegistrationScreen(),
                            ),
                          ),
                    child: const Text('Create account'),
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
