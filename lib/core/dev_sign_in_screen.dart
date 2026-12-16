import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers.dart';

/// TEMPORARY developer sign-in (debug builds only).
///
/// Signs in anonymously and writes a minimal `users/{uid}` profile so the
/// booking engine can be tested before the Identity, Trust & Ban module
/// (phone OTP registration) is merged. Delete once that module lands.
class DevSignInScreen extends ConsumerStatefulWidget {
  const DevSignInScreen({super.key});

  @override
  ConsumerState<DevSignInScreen> createState() => _DevSignInScreenState();
}

class _DevSignInScreenState extends ConsumerState<DevSignInScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _block = TextEditingController();
  final _room = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _block, _room]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cred = await ref.read(firebaseAuthProvider).signInAnonymously();
      await ref
          .read(firestoreProvider)
          .collection('users')
          .doc(cred.user!.uid)
          .set({
        'fullName': _name.text.trim(),
        'phoneNumber': _phone.text.trim(),
        'dormBlock': _block.text.trim().toUpperCase(),
        'roomNumber': _room.text.trim(),
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('F-order · Developer sign-in')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Temporary sign-in for testing the booking engine. '
              'Real registration (phone OTP) comes from the Identity module.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: _required,
            ),
            TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Phone number'),
              keyboardType: TextInputType.phone,
              validator: _required,
            ),
            TextFormField(
              controller: _block,
              decoration: const InputDecoration(labelText: 'Dorm block'),
              validator: _required,
            ),
            TextFormField(
              controller: _room,
              decoration: const InputDecoration(labelText: 'Room number'),
              validator: _required,
            ),
            const SizedBox(height: 24),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Signing in…' : 'Continue'),
            ),
          ],
        ),
      ),
    );
  }
}
