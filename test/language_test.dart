import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forder/app.dart';
import 'package:forder/core/language.dart';
import 'package:forder/core/providers.dart';

void main() {
  testWidgets('Language follows the user between login and registration', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialLanguageProvider.overrideWithValue(const Locale('en')),
          authUidProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: const FOrderApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Test Player');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter exactly six digits'), findsOneWidget);
    await tester.tap(find.byType(LanguageButton));
    await tester.pumpAndSettle();
    expect(find.text('Giriş yap'), findsOneWidget);
    expect(find.text('Tam olarak altı rakam gir'), findsOneWidget);
    expect(find.text('Test Player'), findsOneWidget);
    await tester.ensureVisible(find.text('Hesap oluştur'));
    await tester.tap(find.text('Hesap oluştur'));
    await tester.pumpAndSettle();
    expect(find.text('Kayıt ol'), findsOneWidget);
    await tester.tap(find.byType(LanguageButton));
    await tester.pumpAndSettle();
    expect(find.text('Register'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Test Player'), findsOneWidget);
  });
}
