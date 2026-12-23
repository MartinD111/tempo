import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/core/theme/app_theme.dart';
import 'package:sekcijsko_merjenje/features/drive/drive_screen.dart';
import 'package:sekcijsko_merjenje/features/drive/widgets/dual_speed_display.dart';
import 'package:sekcijsko_merjenje/features/drive/widgets/speedometer_ring.dart';
import 'package:sekcijsko_merjenje/main.dart';
import 'package:sekcijsko_merjenje/tracking/session.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_tracking_port.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Fresh install runs onboarding and triggers native location + notification prompts', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(414, 896);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    SharedPreferences.setMockInitialValues({});
    final port = FakeTrackingPort();
    await t.pumpWidget(TempoApp(port: port, locale: const Locale('sl')));
    await t.pumpAndSettle();

    expect(find.text('Dobrodošli v TEMPO'), findsOneWidget);
    await t.tap(find.text('Naprej'));
    await t.pumpAndSettle();

    expect(find.text('Kako deluje'), findsOneWidget);
    await t.tap(find.text('Naprej'));
    await t.pumpAndSettle();

    expect(find.text('Sistemska dovoljenja'), findsOneWidget);
    await t.tap(find.text('Dovoli dostop in začni'));
    await t.pumpAndSettle();

    expect(port.requests, ['requestPermission', 'requestNotifications']);
    expect(find.text('TRENUTNA'), findsOneWidget);
    expect(find.text('POVPREČNA'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('pref_onboarding_done'), isTrue);
  });

  for (final sl in [true, false]) {
    final language = sl ? 'sl' : 'en';
    testWidgets(
      'manual drive shows the average in the ring and current below ($language)',
      (t) async {
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        t.view.physicalSize = const Size(414, 896);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);

        SharedPreferences.setMockInitialValues({});
        final port = FakeTrackingPort()..values['permission'] = 'granted';
        final session = Session(port);
        addTearDown(port.controller.close);
        addTearDown(session.dispose);
        await t.runAsync(session.init);
        session.catalog = [ManualSectionReplay().section];

        await t.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(isDark: true),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('sl'), Locale('en')],
            locale: Locale(language),
            home: DriveScreen(
              session: session,
              save: ({night, slovene}) async {},
            ),
          ),
        );
        await t.pumpAndSettle();
        final ring = find.byType(SpeedometerRing);
        const testOffset = bool.fromEnvironment('TEMPO_TEST_SPEED_PLUS_3');
        final standardCurrent = sl ? 'TRENUTNA' : 'CURRENT';
        final current = testOffset
            ? '$standardCurrent · TEST +3'
            : standardCurrent;
        const movingSpeed = testOffset ? 75 : 72;
        final average = sl ? 'POVPREČNA' : 'AVERAGE';
        final tripAverage = sl ? 'POVPREČJE VOŽNJE' : 'TRIP AVERAGE';
        final sectionAverage = sl ? 'POVPREČJE ODSEKA' : 'SECTION AVERAGE';

        void expectSpeeds(String label, String ringValue, String below) {
          for (final text in [label, ringValue]) {
            expect(
              find.descendant(of: ring, matching: find.text(text)),
              findsOneWidget,
            );
          }
          final row = find.ancestor(
            of: find.text(session.running ? current : standardCurrent),
            matching: find.byType(Row),
          );
          expect(find.descendant(of: ring, matching: row), findsNothing);
          expect(
            find.descendant(of: row.first, matching: find.text(below)),
            findsOneWidget,
          );
        }

        Future<void> emit(TrackingEvent event) async {
          port.controller.add(event);
          await t.pumpAndSettle();
        }

        expectSpeeds(average, '0', '0');
        expect(find.text(tripAverage), findsNothing);
        await t.tap(find.text(sl ? 'Začni vožnjo' : 'Start drive'));
        await t.pumpAndSettle();
        expect(port.starts, 1);
        expect(port.requests, isEmpty);
        expectSpeeds(tripAverage, '—', '—');
        final replay = ManualSectionReplay();
        await emit(replay.fix(1, -10, 0, north: 40));
        expectSpeeds(tripAverage, '—', '$movingSpeed');
        expect(session.tripAverageKmh, isNull);
        expect(t.widget<SpeedometerRing>(ring).ringFraction, 0);
        expect(t.widget<SpeedometerRing>(ring).status, SpeedStatus.idle);
        await emit(replay.fix(2, -10, 100, north: 40, speed: 0));
        expectSpeeds(tripAverage, '36', '0');
        expect(t.widget<SpeedometerRing>(ring).ringFraction, 36 / 160);
        await emit(replay.fix(3, -10, 200, north: 40, speed: -1));
        expectSpeeds(tripAverage, '36', '—');

        await emit(replay.fix(4, -10, 300));
        await emit(replay.fix(5, 10, 700));
        expect(find.text(tripAverage), findsOneWidget);
        await emit(replay.fix(6, 40, 1800));
        expectSpeeds(sectionAverage, '111', '$movingSpeed');
        expect(find.text(tripAverage), findsNothing);
        final banner = find.textContaining(
          sl ? 'Za varno povprečje vozi' : 'to stay within limit',
        );
        expect(banner, findsOneWidget);

        await emit(replay.fix(7, 105, 2800));
        expectSpeeds(sectionAverage, '162', '$movingSpeed');
        expect(
          find.text(sl ? 'Konec odseka' : 'Section complete'),
          findsOneWidget,
        );
        await emit(replay.fix(8, 120, 2850));
        expect(find.text(tripAverage), findsOneWidget);
        expect(banner, findsNothing);

        await t.tap(find.text(sl ? 'Končaj vožnjo' : 'Stop drive'));
        await t.pumpAndSettle();
        expectSpeeds(average, '0', '0');
        expect(session.tripAverageKmh, isNull);
      },
    );
  }

  testWidgets('test offset changes only the moving current speed display', (
    tester,
  ) async {
    Future<void> render(double? current, {double? sectionAverage}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(isDark: true),
          home: Scaffold(
            body: DualSpeedDisplay(
              currentKmh: current,
              averageKmh: sectionAverage,
              status: SpeedStatus.idle,
              isActive: true,
              showTripAverage: true,
              tripAverageKmh: 60,
              testCurrentPlusThree: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await render(72);
    final ring = find.byType(SpeedometerRing);
    expect(tester.widget<SpeedometerRing>(ring).displaySpeedKmh, 60);
    expect(find.text('CURRENT · TEST +3'), findsOneWidget);
    expect(find.text('TRIP AVERAGE'), findsOneWidget);
    expect(find.text('75'), findsOneWidget);

    await render(72, sectionAverage: 99);
    expect(tester.widget<SpeedometerRing>(ring).displaySpeedKmh, 99);
    expect(tester.widget<SpeedometerRing>(ring).ringFraction, 99 / 160);
    expect(find.text('75'), findsOneWidget);

    await render(0);
    expect(find.text('0'), findsOneWidget);
    await render(null);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('DualSpeedDisplay hides pacing when within limit and shows recovery speed when over limit', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await t.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(isDark: true),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('sl'), Locale('en')],
        locale: const Locale('sl'),
        home: const Scaffold(
          body: DualSpeedDisplay(
            currentKmh: 122,
            averageKmh: 124,
            status: SpeedStatus.safe,
            isActive: true,
            limitKmh: 130,
            lengthMeters: 10000,
            remainingMeters: 4000,
            elapsedSeconds: 174,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('122'), findsOneWidget);
    expect(t.widget<Text>(find.text('122')).style?.fontSize, 36);
    expect(find.text('124'), findsOneWidget);
    expect(find.textContaining('Za varno povprečje vozi'), findsNothing);

    await t.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(isDark: true),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('sl'), Locale('en')],
        locale: const Locale('sl'),
        home: const Scaffold(
          body: DualSpeedDisplay(
            currentKmh: 138,
            averageKmh: 138,
            status: SpeedStatus.over,
            isActive: true,
            limitKmh: 130,
            lengthMeters: 10000,
            remainingMeters: 4000,
            elapsedSeconds: 156.5,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('Za varno povprečje vozi'), findsOneWidget);
    expect(find.textContaining('km/h'), findsWidgets);
  });
}
