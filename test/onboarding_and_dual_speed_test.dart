import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/core/theme/app_theme.dart';
import 'package:sekcijsko_merjenje/features/drive/widgets/dual_speed_display.dart';
import 'package:sekcijsko_merjenje/main.dart';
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
