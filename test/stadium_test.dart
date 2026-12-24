import 'package:forder/core/language.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:forder/core/providers.dart';
import 'package:forder/core/stadium.dart';
import 'package:forder/features/booking/application/booking_providers.dart';
import 'package:forder/features/booking/domain/match_slot.dart';
import 'package:forder/features/booking/domain/player_profile.dart';
import 'package:forder/features/booking/presentation/booking_calendar_screen.dart';
import 'package:forder/features/booking/presentation/widgets/slot_details_sheet.dart';

void main() {
  testWidgets(
    'Day selection works during opening lights and tickets open details',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime.utc(2026, 8, 3, 12);
      final start = DateTime.utc(2026, 8, 3, 16);
      final slot = MatchSlot(
        matchId: 'test',
        startTime: start,
        endTime: start.add(const Duration(hours: 1)),
        regularPlayerIds: List.generate(14, (i) => 'p$i'),
        substitutePlayerIds: const ['sub'],
        isPersisted: true,
      );
      final scope = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          nowProvider.overrideWith((ref) => Stream.value(now)),
          bookingUidProvider.overrideWithValue('guest'),
          pitchProvider.overrideWith(
            (ref) => Stream.value((name: 'F-order', open: true)),
          ),
          myProfileProvider.overrideWith(
            (ref) => Stream.value(
              const PlayerProfile(
                uid: 'guest',
                fullName: 'Test Player',
                phoneNumber: '+905551234567',
                roomNumber: '301',
              ),
            ),
          ),
          myActiveBookingsProvider.overrideWith((ref) => Stream.value([])),
          daySlotsProvider.overrideWith(
            (ref, day) => Stream.value([
              slot,
              MatchSlot(
                matchId: 'second',
                startTime: start.add(const Duration(hours: 1)),
                endTime: start.add(const Duration(hours: 2)),
                regularPlayerIds: List.generate(9, (i) => 'p$i'),
                isPersisted: true,
              ),
              MatchSlot.virtual(start.add(const Duration(hours: 2))),
            ]),
          ),
          slotProvider.overrideWith((ref, time) => Stream.value(slot)),
        ],
      );
      addTearDown(scope.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: Consumer(
            builder: (context, ref, _) => MaterialApp(
              locale: ref.watch(languageProvider) ?? const Locale('en'),
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              supportedLocales: supportedLanguages,
              debugShowCheckedModeBanner: false,
              theme: stadiumTheme(),
              home: const BookingCalendarScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('04'));
      await tester.pump();
      expect(scope.read(selectedDayProvider).day, 4);
      await tester.tap(find.byType(LanguageButton));
      await tester.pumpAndSettle();
      expect(find.text('Bugün'), findsOneWidget);
      expect(find.text('4 Ağustos Salı'), findsOneWidget);
      expect(find.text('YEDEK OL'), findsOneWidget);
      expect(scope.read(selectedDayProvider).day, 4);
      await tester.tap(find.byType(LanguageButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(scope.read(selectedDayProvider).day, 3);
      expect(find.text('JOIN AS SUBSTITUTE'), findsOneWidget);
      expect(find.text('BOOK A SPOT'), findsWidgets);
      tester.view.physicalSize = const Size(320, 680);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.drag(find.text('Today'), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(find.text('09').hitTestable(), findsOneWidget);
      await tester.tap(find.text('19:00 – 20:00'));
      await tester.pumpAndSettle();
      expect(find.byType(SlotDetailsSheet), findsOneWidget);
    },
  );
}
