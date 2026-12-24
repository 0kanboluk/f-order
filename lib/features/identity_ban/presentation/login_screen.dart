import 'package:forder/core/language.dart';

import '../../../core/stadium.dart';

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
  String Function(AppStrings)? _error;

  bool _validated = false;
  Locale? _lastLocale;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    if (_lastLocale != null && _lastLocale != locale && _validated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _formKey.currentState?.validate();
      });
    }
    _lastLocale = locale;
  }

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
    _validated = true;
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
          () => _error = (words) => error is FirebaseException
              ? words.pick(
                  'Login failed (${error.code}). Check your name, block, room and PIN.',
                  'Giriş başarısız (${error.code}). Ad, blok, oda ve PIN bilgilerini kontrol et.',
                )
              : words.pick(
                  'Check your registration and account status.',
                  'Kayıt bilgilerini ve hesap durumunu kontrol et.',
                ),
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
        title: Text(context.words.forgot),
        content: Text(context.words.help),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.words.ok),
          ),
        ],
      ),
    );
  }

  /// Builds the login form and registration navigation
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stadium(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(width: double.infinity, child: StadiumTitle()),
                        Positioned(right: 0, top: 0, child: LanguageButton()),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.words.loginHint,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _name,
                      keyboardType: TextInputType.name,
                      decoration: InputDecoration(
                        labelText: context.words.name,
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                      validator: (value) => context.words.validation(
                        ProfileValidator.validateFullName(value),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _block,
                      decoration: InputDecoration(
                        labelText: context.words.block,
                      ),
                      validator: (value) => context.words.validation(
                        ProfileValidator.validateDormBlock(value),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _room,
                      decoration: InputDecoration(
                        labelText: context.words.room,
                      ),
                      validator: (value) => context.words.validation(
                        ProfileValidator.validateRoomNumber(value),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      keyboardType: TextInputType.number,
                      obscureText: _hidePassword,
                      decoration: InputDecoration(
                        labelText: context.words.pin,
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
                      validator: (value) => context.words.validation(
                        ProfileValidator.validatePassword(value),
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_error != null) ...[
                      Text(
                        _error!(context.words),
                        style: const TextStyle(color: Colors.red),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      onPressed: _busy ? null : _login,
                      child: Text(
                        _busy ? context.words.wait : context.words.signIn,
                      ),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _showPasswordHelp,
                      child: Text(context.words.forgot),
                    ),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const RegistrationScreen(),
                              ),
                            ),
                      child: Text(context.words.create),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
