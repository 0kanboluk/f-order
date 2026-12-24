import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/auth_gate.dart';
import 'core/language.dart';
import 'core/stadium.dart';

class FOrderApp extends ConsumerWidget {
  const FOrderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'F-order',
      locale: ref.watch(languageProvider),
      supportedLocales: supportedLanguages,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: stadiumTheme(),
      home: const AuthGate(),
    );
  }
}
