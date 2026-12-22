import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/main.dart';
import 'package:sekcijsko_merjenje/tracking/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_tracking_port.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeTrackingPort port;
  setUp(() {
    SharedPreferences.setMockInitialValues({'pref_onboarding_done': true});
    port = FakeTrackingPort();
  });
  testWidgets('Demo plays without prompts, even after denial', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(414, 896);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await rootBundle.loadString('assets/demo/route.json');
      await rootBundle.loadString('assets/demo/drive.gpx');
    });
    await t.pumpWidget(TempoApp(port: port, locale: const Locale('en')));
    await t.pumpAndSettle();
    expect(port.requests, isEmpty);
    await t.tap(find.text('Start drive'));
    await t.pumpAndSettle();
    expect(port.requests, isEmpty);
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(port.requests, ['requestPermission']);
    expect(find.text('Open settings'), findsOneWidget);
    await t.ensureVisible(find.text('Demo drive'));
    await t.tap(find.text('Demo drive'));
    await t.pump();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('DEMO'), findsWidgets);
    expect(port.requests, hasLength(1));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(
      find.text('Section complete'),
      findsOneWidget,
      reason: t
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .join(' '),
    );
    expect(port.alerts, isEmpty);
    await t.ensureVisible(find.text('End demo'));
    await t.tap(find.text('End demo'));
    await t.pumpAndSettle();
    expect(port.starts, 0);
  });
  testWidgets('Slovenian settings remain reachable at large text', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(340, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(TempoApp(port: port, locale: const Locale('sl')));
    await t.pumpAndSettle();
    expect(find.text('Pripravljenost'), findsOneWidget);
    expect(find.text('TRENUTNA'), findsOneWidget);
    expect(find.text('POVPREČNA'), findsOneWidget);
    await t.tap(find.text('Odseki'));
    await t.pumpAndSettle();
    expect(find.text('Podmilj – Ločica (Trojane)'), findsOneWidget);
    expect(find.text('Demo vožnja'), findsOneWidget);
    await t.tap(find.text('Zgodovina'));
    await t.pumpAndSettle();
    expect(find.text('Zgodovina je prazna'), findsOneWidget);
    await t.tap(find.byTooltip('Nastavitve'));
    await t.pumpAndSettle();
    expect(find.text('Opozorila'), findsOneWidget);
    expect(find.text('Politika zasebnosti'), findsOneWidget);
    expect(find.text('Pogoji uporabe'), findsOneWidget);
    expect(port.requests, isEmpty);
  });
  test(
    'revocation stops manual tracking and settings return never prompts',
    () async {
      port.values['permission'] = 'granted';
      final s = Session(port);
      addTearDown(s.dispose);
      await s.init();
      await s.manual();
      expect(s.running, isTrue);
      port.values['permission'] = 'approximate';
      await s.refresh();
      expect(s.running, isFalse);
      expect(port.stops, 1);
      await s.refresh();
      expect(port.requests, isEmpty);
    },
  );
  test(
    'automatic opt-out disarms triggers without stopping a manual trip',
    () async {
      port.values.addAll({
        'permission': 'granted',
        'background': true,
        'motion': true,
      });
      final s = Session(port);
      addTearDown(s.dispose);
      await s.init();
      await s.automatic(true);
      expect(s.access.automatic, isTrue);
      await s.manual();
      await s.automatic(false);
      expect(s.access.automatic, isFalse);
      expect(s.running, isTrue);
      await s.stop();
      expect(port.stops, 1);
    },
  );
}
