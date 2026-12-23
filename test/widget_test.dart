import 'dart:convert';

import 'package:flutter/cupertino.dart' show CupertinoSwitch;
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
  testWidgets('Startup displays valid history beside malformed stored rows', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(414, 896);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final old = {
      'id': 'old',
      'sectionName': 'Older drive',
      'averageSpeedKmh': 95,
      'speedLimitKmh': 100.0,
      'completedAt': '2026-12-20T10:00:00Z',
    };
    final raw = jsonEncode([
      {...old, 'id': 'bad-date', 'completedAt': 'yesterday'},
      old,
      {...old, 'id': 'bad-number', 'averageSpeedKmh': '90'},
      {'id': 'missing-fields'},
      {...old, 'id': 'bad-id', 'sectionName': false},
      null,
      {
        ...old,
        'id': 'recent',
        'sectionId': 'a1-podmilj-locica-mb',
        'sectionName': 'Recent drive',
        'highway': 'A1',
        'direction': 'smer Maribor',
        'lengthMeters': 11906,
        'durationSeconds': 400,
        'completedAt': '2026-12-21T11:00:00Z',
      },
    ]);
    SharedPreferences.setMockInitialValues({
      'pref_onboarding_done': true,
      'tempo_drive_history_v1': raw,
    });

    await t.pumpWidget(TempoApp(port: port, locale: const Locale('en')));
    await t.pumpAndSettle();
    expect(find.text('Start drive'), findsOneWidget);
    await t.tap(find.text('History'));
    await t.pumpAndSettle();
    expect(find.text('Recent drive'), findsOneWidget);
    expect(find.text('Older drive'), findsOneWidget);
    expect(find.text('bad-number'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('tempo_drive_history_v1'), raw);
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
    expect(port.requests, ['requestPermission']);
    expect(find.text('Open settings'), findsOneWidget);
    port.values['permission'] = 'deniedForever';
    await t.ensureVisible(find.text('Start drive'));
    await t.tap(find.text('Start drive'));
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
    await t.ensureVisible(find.text('Politika zasebnosti'));
    await t.tap(find.text('Politika zasebnosti'));
    await t.pumpAndSettle();
    expect(find.textContaining('Frenkova ulica 23'), findsOneWidget);
    expect(find.textContaining('info@amssolutions.biz'), findsWidgets);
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
      await s.manageLocation();
      expect(port.requests, ['openAppSettings']);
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

  Future<void> openSettings(WidgetTester t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(414, 896);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(TempoApp(port: port, locale: const Locale('en')));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
  }

  Future<void> tapAutomaticStart(WidgetTester t) async {
    final row = find
        .ancestor(of: find.text('Automatic start'), matching: find.byType(Row))
        .first;
    final toggle = find.descendant(
      of: row,
      matching: find.byType(CupertinoSwitch),
    );
    await t.ensureVisible(toggle);
    await t.tap(toggle);
    await t.pumpAndSettle();
  }

  const disclosure =
      'Tempo uses location in the background, even when the app is closed '
      'or not in use, to start a drive automatically before an average-speed '
      'section. Location stays on your phone. You can turn this off at any time.';

  testWidgets('automatic start explains itself before any prompt', (t) async {
    port.values['permission'] = 'granted';
    await openSettings(t);
    expect(find.text('DEBUG EXPERIMENT'), findsNothing);
    // Until field validation the screen must not promise it works.
    expect(find.textContaining('not yet verified'), findsOneWidget);
    await tapAutomaticStart(t);
    expect(find.textContaining(disclosure), findsOneWidget);
    expect(port.requests, isEmpty);
    await t.tap(find.text('Continue'));
    await t.pumpAndSettle();
    expect(port.requests, ['requestBackground']);
  });

  testWidgets('declining automatic start leaves manual drives', (t) async {
    port.values['permission'] = 'granted';
    await openSettings(t);
    await tapAutomaticStart(t);
    await t.tap(find.text('Use manual mode'));
    await t.pumpAndSettle();
    expect(port.requests, isEmpty);
    expect(port.values['automatic'], isNull);
    await t.tap(find.byTooltip('Drive'));
    await t.pumpAndSettle();
    await t.tap(find.text('Start drive'));
    await t.pumpAndSettle();
    expect(port.starts, 1);
  });

  for (final (name, state, reason) in [
    (
      'without precise location',
      {'permission': 'approximate'},
      'Paused: precise location is off.',
    ),
    (
      'without Always',
      {'background': false},
      'Paused: location is not allowed all the time.',
    ),
    (
      'without Background App Refresh',
      {'backgroundRefresh': false},
      'Paused: Background App Refresh is off.',
    ),
  ]) {
    testWidgets('automatic start $name says why it is paused', (t) async {
      port.values.addAll({
        'permission': 'granted',
        'background': true,
        'optedIn': true,
        'automatic': false,
        ...state,
      });
      await openSettings(t);
      await t.ensureVisible(find.text(reason));
      await t.tap(find.text(reason));
      await t.pumpAndSettle();
      expect(port.requests, ['openAppSettings']);
    });
  }
}
