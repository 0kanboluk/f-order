import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/language.dart';
import 'firebase_options.dart';

/// Run against the local Firebase Emulator Suite with:
///   flutter run --dart-define=USE_FIREBASE_EMULATORS=true
const _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (!_useEmulators &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android) {
    await FirebaseAppCheck.instance.activate();
  }

  if (kIsWeb) {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
      webExperimentalForceLongPolling: true,
    );
  }

  if (_useEmulators) {
    // Android emulators reach the host machine via 10.0.2.2.
    final host = defaultTargetPlatform == TargetPlatform.android && !kIsWeb
        ? '10.0.2.2'
        : 'localhost';
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    if (kIsWeb) {
      await FirebaseAuth.instance.setPersistence(Persistence.SESSION);
    }
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  }

  final locale = await readLanguage();
  runApp(
    ProviderScope(
      overrides: [initialLanguageProvider.overrideWithValue(locale)],
      child: const FOrderApp(),
    ),
  );
}
