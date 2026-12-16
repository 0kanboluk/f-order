// PLACEHOLDER — replace by running:
//
//   dart pub global activate flutterfire_cli
//   flutterfire configure
//
// `flutterfire configure` overwrites this file with the real options of your
// Firebase project. Until then the app throws at startup.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
        'Firebase is not configured yet. Run `flutterfire configure` in the '
        'project root to generate lib/firebase_options.dart.',
      );
}
