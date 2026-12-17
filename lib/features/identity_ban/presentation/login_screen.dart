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
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  /// Releases resources associated with the input fields
  @override
  void dispose() {
    _email.dispose();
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
          .login(email: _email.text, password: _password.text);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Login failed. Check your credentials or account status.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Requests a password reset without disclosing account existence
  Future<void> _resetPassword() async {
    if (_busy) return;

    final error = ProfileValidator.validateEmail(_email.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    setState(() => _busy = true);

    try {
      await ref.read(authServiceProvider).resetPassword(_email.text);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('If the account exists, a reset email will be sent.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to process password reset.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Builds the login form and registration navigation
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('F-order')),
      body: SafeArea(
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
              const SizedBox(height: 32),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: ProfileValidator.validateEmail,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: _hidePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _hidePassword ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () {
                      setState(() => _hidePassword = !_hidePassword);
                    },
                  ),
                ),
                validator: ProfileValidator.validatePassword,
              ),
              const SizedBox(height: 24),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Colors.red)),
              FilledButton(
                onPressed: _busy ? null : _login,
                child: Text(_busy ? 'Please wait...' : 'Sign in'),
              ),
              TextButton(
                onPressed: _busy ? null : _resetPassword,
                child: const Text('Forgot password?'),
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
    );
  }
}
