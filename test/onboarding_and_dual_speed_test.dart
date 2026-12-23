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
      'manual drive shows current and average in the ring ($language)',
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

        void expectRing(String label, String value, {required bool compact}) {
          for (final text in [label, value]) {
            expect(
              find.descendant(of: ring, matching: find.text(text)),
              findsOneWidget,
            );
          }
          final compactLabel = find.text(
            session.running ? current : standardCurrent,
          );
          expect(compactLabel, findsOneWidget);
          expect(
            find.descendant(of: ring, matching: compactLabel),
            compact ? findsNothing : findsOneWidget,
          );
        }

        Future<void> emit(TrackingEvent event) async {
          port.controller.add(event);
          await t.pumpAndSettle();
        }

        expectRing(average, '0', compact: true);
        expect(find.text(tripAverage), findsNothing);
        await t.tap(find.text(sl ? 'Začni vožnjo' : 'Start drive'));
        await t.pumpAndSettle();
        expect(port.starts, 1);
        expect(port.requests, isEmpty);
        expectRing(current, '—', compact: false);
        expect(find.text(tripAverage), findsOneWidget);
        final replay = ManualSectionReplay();
        await emit(replay.fix(1, -10, 0, north: 40));
        expectRing(current, '$movingSpeed', compact: false);
        expect(session.tripAverageKmh, isNull);
        expect(t.widget<SpeedometerRing>(ring).ringFraction, movingSpeed / 160);
        expect(t.widget<SpeedometerRing>(ring).status, SpeedStatus.idle);
        await emit(replay.fix(2, -10, 100, north: 40, speed: 0));
        expectRing(current, '0', compact: false);
        expect(find.text('36'), findsOneWidget);
        await emit(replay.fix(3, -10, 200, north: 40, speed: -1));
        expectRing(current, '—', compact: false);

        await emit(replay.fix(4, -10, 300));
        await emit(replay.fix(5, 10, 700));
        expectRing(current, '$movingSpeed', compact: false);
        await emit(replay.fix(6, 40, 1800));
        expectRing(sectionAverage, '111', compact: true);
        expect(find.text(tripAverage), findsNothing);
        final banner = find.textContaining(
          sl ? 'Za varno povprečje vozi' : 'to stay within limit',
        );
        expect(banner, findsOneWidget);

        await emit(replay.fix(7, 105, 2800));
        expectRing(sectionAverage, '162', compact: true);
        expect(
          find.text(sl ? 'Konec odseka' : 'Section complete'),
          findsOneWidget,
        );
        await emit(replay.fix(8, 120, 2850));
        expectRing(current, '$movingSpeed', compact: false);
        expect(find.text(tripAverage), findsOneWidget);
        expect(banner, findsNothing);

        await t.tap(find.text(sl ? 'Končaj vožnjo' : 'Stop drive'));
        await t.pumpAndSettle();
        expectRing(average, '0', compact: true);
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
    expect(tester.widget<SpeedometerRing>(ring).displaySpeedKmh, 75);
    expect(find.text('CURRENT · TEST +3'), findsOneWidget);
    expect(find.text('TRIP AVERAGE'), findsOneWidget);
    expect(find.text('60'), findsOneWidget);

    await render(72, sectionAverage: 99);
    expect(tester.widget<SpeedometerRing>(ring).displaySpeedKmh, 99);
    expect(tester.widget<SpeedometerRing>(ring).ringFraction, 99 / 160);
    expect(find.text('75'), findsOneWidget);

    await render(0);
    expect(tester.widget<SpeedometerRing>(ring).displaySpeedKmh, 0);
    await render(null);
    expect(tester.widget<SpeedometerRing>(ring).displaySpeedKmh, isNull);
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
