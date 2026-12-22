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
        final replay = ManualSectionReplay();
        session.catalog = [replay.section];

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
        final current = sl ? 'TRENUTNA' : 'CURRENT';
        final average = sl ? 'POVPREČNA' : 'AVERAGE';

        void expectRing(String label, String value, {required bool compact}) {
          for (final text in [label, value]) {
            expect(
              find.descendant(of: ring, matching: find.text(text)),
              findsOneWidget,
            );
          }
          final compactLabel = find.text(current);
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
        await t.tap(find.text(sl ? 'Začni vožnjo' : 'Start drive'));
        await t.pumpAndSettle();
        expect(port.starts, 1);
        expect(port.requests, isEmpty);
        expectRing(current, '—', compact: false);
        await emit(replay.fix(1, -10, 0, north: 40));
        expectRing(current, '72', compact: false);
        expect(t.widget<SpeedometerRing>(ring).ringFraction, 72 / 160);
        expect(t.widget<SpeedometerRing>(ring).status, SpeedStatus.idle);
        await emit(replay.fix(2, -10, 100, north: 40, speed: 0));
        expectRing(current, '0', compact: false);
        await emit(replay.fix(3, -10, 200, north: 40, speed: -1));
        expectRing(current, '—', compact: false);

        await emit(replay.fix(4, -10, 300));
        await emit(replay.fix(5, 10, 700));
        expectRing(current, '72', compact: false);
        await emit(replay.fix(6, 40, 1800));
        expectRing(average, '111', compact: true);
        final banner = find.textContaining(
          sl ? 'Za varno povprečje vozi' : 'to stay within limit',
        );
        expect(banner, findsOneWidget);

        await emit(replay.fix(7, 105, 2800));
        expectRing(average, '162', compact: true);
        expect(
          find.text(sl ? 'Konec odseka' : 'Section complete'),
          findsOneWidget,
        );
        await emit(replay.fix(8, 120, 2850));
        expectRing(current, '72', compact: false);
        expect(banner, findsNothing);

        await t.tap(find.text(sl ? 'Končaj vožnjo' : 'Stop drive'));
        await t.pumpAndSettle();
        expectRing(average, '0', compact: true);
      },
    );
  }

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
