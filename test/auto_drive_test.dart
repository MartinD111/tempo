import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/domain/section_engine.dart';
import 'package:sekcijsko_merjenje/main.dart';
import 'package:sekcijsko_merjenje/tracking/session.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_tracking_port.dart';

typedef Step = ({double lat, double lon, double heading});

const _ferrarska = 'test-koper-ferrarska';
const _ferrarskaBack = 'test-koper-ferrarska-nazaj';
const _ankaran = 'test-ankaran-soncni-park-center';
const _perDegree = math.pi * 6371000 / 180;

/// One point per second along a catalog section, with road before and after it.
List<Step> road(
  String sectionId, {
  double before = 2000,
  double after = 3500,
  double speed = 35,
}) {
  final catalog =
      jsonDecode(File('assets/data/catalog.json').readAsStringSync())
          as Map<String, Object?>;
  final section = (catalog['sections']! as List<Object?>)
      .cast<Map<String, Object?>>()
      .firstWhere((s) => s['id'] == sectionId);
  final line = [
    for (final p in section['polyline']! as List<Object?>)
      (lat: (p! as List)[0] as num, lon: (p as List)[1] as num),
  ];
  ({num lat, num lon}) extend(
    ({num lat, num lon}) from,
    ({num lat, num lon}) towards,
    double meters,
  ) {
    final scale = math.cos(from.lat * math.pi / 180);
    final north = (from.lat - towards.lat) * _perDegree;
    final east = (from.lon - towards.lon) * _perDegree * scale;
    final length = math.sqrt(north * north + east * east);
    return (
      lat: from.lat + north / length * meters / _perDegree,
      lon: from.lon + east / length * meters / _perDegree / scale,
    );
  }

  final points = [
    extend(line.first, line[1], before),
    ...line,
    extend(line.last, line[line.length - 2], after),
  ];
  final steps = <Step>[];
  var offset = 0.0;
  var next = 0.0;
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1];
    final b = points[i];
    final north = (b.lat - a.lat) * _perDegree;
    final east = (b.lon - a.lon) * _perDegree * math.cos(a.lat * math.pi / 180);
    final length = math.sqrt(north * north + east * east);
    final heading = (math.atan2(east, north) * 180 / math.pi + 360) % 360;
    while (next < offset + length) {
      final f = (next - offset) / length;
      steps.add((
        lat: a.lat + f * (b.lat - a.lat),
        lon: a.lon + f * (b.lon - a.lon),
        heading: heading,
      ));
      next += speed;
    }
    offset += length;
  }
  return steps;
}

TrackingEvent event(
  int sequence,
  Step step,
  int ms, {
  String session = 'local',
  double speed = 35,
  double accuracy = 4,
}) => TrackingEvent.decode({
  'version': 1,
  'kind': 'fix',
  'source': 'automatic',
  'sessionId': session,
  'sequence': sequence,
  'timestampMs': ms,
  'receivedMs': ms,
  'monotonicMs': ms,
  'latitude': step.lat,
  'longitude': step.lon,
  'accuracyMeters': accuracy,
  'speedMps': speed,
  'headingDeg': step.heading,
});

/// About 500 m before the Logatec entry, on the way to Ljubljana.
const Step nearLogatec = (lat: 45.9082, lon: 14.2579, heading: 25);
const Step nowhere = (lat: 46.5, lon: 14.0, heading: 90);

class _WakingPort extends FakeTrackingPort {
  bool sent = false;
  @override
  Future<List<TrackingEvent>> recover(int after) async {
    if (!sent) {
      sent = true;
      controller.add(
        event(1, nearLogatec, DateTime.now().millisecondsSinceEpoch),
      );
    }
    return super.recover(after);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeTrackingPort port;
  late Session s;
  var now = 1700000000000;
  var sequence = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sequence = 0;
    port = FakeTrackingPort();
    port.values.addAll({
      'permission': 'granted',
      'notifications': true,
      'background': true,
    });
    s = Session(port, clock: () => now);
    await s.init();
    s.alerts = true;
  });
  tearDown(() async {
    s.dispose();
    await port.controller.close();
  });

  Future<void> drive(
    Iterable<Step> steps, {
    String session = 'local',
    double speed = 35,
    bool Function()? until,
  }) async {
    for (final step in steps) {
      if (until?.call() ?? false) return;
      now += 1000;
      port.controller.add(
        event(++sequence, step, now, session: session, speed: speed),
      );
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> wake({String session = 'local'}) async {
    port.wake(sessionId: session);
    await s.refresh();
  }

  test('a wake near a portal becomes a drive, measures it and ends', () async {
    await wake();
    await drive(road('a1-logatec-vrhnika-lj'));
    expect(port.promoted, ['Logatec – Vrhnika']);
    expect(port.alerts, ['autoStart', 'enter', 'exit']);
    expect(s.history.records, hasLength(1));
    expect(s.history.records.single.averageSpeedKmh, closeTo(126, 3));
    expect(port.ended, ['completed']);
    expect(s.active, isFalse);
    expect(s.issue, isNull);
  });

  test('a jam through the portal is still measured and recorded', () async {
    await wake();
    await drive(road('a1-podmilj-locica-mb', before: 1500, speed: 5), speed: 5);
    expect(port.promoted, ['Podmilj – Ločica (Trojane)']);
    expect(s.history.records, hasLength(1));
    expect(port.ended, ['completed']);
  });

  test('stop during an automatic drive keeps opt-in', () async {
    await wake();
    await drive(
      road('a1-logatec-vrhnika-lj'),
      until: () => port.promoted.isNotEmpty,
    );
    expect(s.automaticDrive, isTrue);
    await s.stop();
    expect(port.ended, ['user']);
    expect(port.stops, 0);
    expect(port.values['automatic'], isTrue);
    expect(s.active, isFalse);
  });

  test('stop while still waiting ends only this wake', () async {
    await wake();
    await s.stop();
    expect(port.ended, ['user']);
    expect(port.values['automatic'], isTrue);
  });

  test('a waiting wake gives way to a manual drive', () async {
    await wake();
    await s.manual();
    expect(port.ended, ['manual']);
    expect(port.starts, 1);
    expect(s.running, isTrue);
    expect(s.automaticDrive, isFalse);
    expect(s.issue, isNull);
  });

  test('losing Always keeps opt-in and shows the background issue', () async {
    port.values.addAll({'optedIn': true, 'automatic': true});
    port.values['background'] = false;
    await s.refresh();
    expect(s.issue, Issue.background);
    expect(port.values['automatic'], isTrue);
    port.values['background'] = true;
    await s.refresh();
    expect(s.issue, isNull);
  });

  test('replayed fixes can promote but send no late alert', () async {
    now += 1000;
    port.queue.add(event(1, nearLogatec, now, session: 'wake'));
    sequence = 1;
    await wake(session: 'wake');
    await Future<void>.delayed(Duration.zero);
    expect(port.promoted, ['Logatec – Vrhnika']);
    expect(port.alerts, isEmpty);
    await drive([nearLogatec], session: 'wake');
    expect(port.alerts, ['autoStart']);
  });

  test('the paused A2 section starts a drive without an average', () async {
    await wake();
    var averages = 0;
    s.addListener(() {
      if (s.reading.averageKmh != null) averages++;
    });
    await drive(road('a2-grosuplje-visnja-gora-nm', before: 2500));
    expect(port.promoted, ['Grosuplje – Višnja Gora']);
    expect(port.alerts, ['autoStart']);
    expect(averages, 0);
    expect(s.history.records, isEmpty);
    expect(port.ended, ['passed']);
  });

  test('a manual drive is never ended by the gate', () async {
    await s.manual();
    await drive(List.filled(400, nowhere));
    expect(port.promoted, isEmpty);
    expect(port.ended, isEmpty);
    expect(s.running, isTrue);
  });

  test('a manual drive records its section and stops after the exit', () async {
    await s.manual();
    await drive(road('a1-logatec-vrhnika-lj'));
    expect(s.history.records, hasLength(1));
    expect(s.history.records.single.sectionId, 'a1-logatec-vrhnika-lj');
    expect(port.stops, 1);
    expect(port.ended, isEmpty);
    expect(s.active, isFalse);
    expect(s.issue, isNull, reason: 'a planned end is not a fault');
  });

  test(
    'a drive ends past the exit even when the exit was not measured',
    () async {
      for (final manual in [true, false]) {
        if (manual) {
          await s.manual();
        } else {
          port.stops = 0;
          await wake(session: 'second');
        }
        final session = manual ? 'local' : 'second';
        sequence = 0;
        final steps = road(_ankaran, before: 300, after: 1500, speed: 12);
        final exit = SectionCatalog.parse(
          File('assets/data/catalog.json').readAsStringSync(),
        ).firstWhere((s) => s.id == _ankaran).exit.a;
        for (final step in steps) {
          final near =
              ((step.lat - exit.latitude) * _perDegree).abs() < 60 &&
              ((step.lon - exit.longitude) * _perDegree * .7).abs() < 60;
          now += 1000;
          port.controller.add(
            event(
              ++sequence,
              step,
              now,
              session: session,
              speed: 12,
              accuracy: near ? 25 : 4,
            ),
          );
          await Future<void>.delayed(Duration.zero);
        }
        expect(s.history.records, isEmpty, reason: 'no guessed result');
        expect(s.active, isFalse, reason: 'manual=$manual');
        if (manual) {
          expect(port.stops, 1);
        } else {
          expect(port.ended, ['passed']);
        }
      }
    },
  );

  group('Ferrarska ulica both ways', () {
    /// Waits in one place, as before the zebra crossings on this road.
    Future<void> stand(Step at, {required double accuracy}) async {
      for (var second = 0; second < 25; second++) {
        now += 1000;
        // A receiver at rest still moves its position a little.
        final jitter = second.isEven ? 2e-7 : -2e-7;
        final step = (lat: at.lat + jitter, lon: at.lon, heading: at.heading);
        port.controller.add(
          event(++sequence, step, now, speed: 0, accuracy: accuracy),
        );
        await Future<void>.delayed(Duration.zero);
      }
    }

    /// Moves a step sideways, to the right of the direction of travel.
    Step aside(Step s, double meters) {
      final right = (s.heading + 90) * math.pi / 180;
      return (
        lat: s.lat + meters * math.cos(right) / _perDegree,
        lon:
            s.lon +
            meters *
                math.sin(right) /
                _perDegree /
                math.cos(s.lat * math.pi / 180),
        heading: s.heading,
      );
    }

    for (final (id, name) in [
      (_ferrarska, 'Ferrarska ulica'),
      (_ferrarskaBack, 'Ferrarska ulica (nazaj)'),
    ]) {
      test('$name starts by itself, measures and ends', () async {
        await wake();
        await drive(road(id, before: 300, after: 600, speed: 11), speed: 11);
        expect(port.promoted, [name]);
        expect(port.alerts, ['autoStart', 'enter', 'exit']);
        expect(s.history.records.single.sectionId, id);
        expect(s.history.records.single.averageSpeedKmh, closeTo(39.6, 1.5));
        expect(port.ended, ['completed']);
      });

      // Towards the median the other carriageway is only a few meters away.
      for (final (offset, accuracy) in [
        (0.0, 3.0),
        (0.0, 5.0),
        (0.0, 8.0),
        (-4.0, 4.0),
        (3.0, 8.0),
      ]) {
        test('$name survives a stop, $offset m off, ±$accuracy m', () async {
          await wake();
          final steps = [
            for (final s in road(id, before: 300, after: 600, speed: 11))
              aside(s, offset),
          ];
          const stop = 50; // Seconds: past the entry, well before the exit.
          await drive(steps.take(stop), speed: 11);
          expect(s.reading.phase, SectionPhase.measuring);
          await stand(steps[stop - 1], accuracy: accuracy);
          expect(s.reading.phase, SectionPhase.measuring);
          await drive(steps.skip(stop), speed: 11);
          final record = s.history.records.single;
          expect(record.sectionId, id);
          expect(record.durationSeconds, closeTo(505 / 11 + 25, 3));
        });
      }
    }

    test('turning back at the roundabout measures both directions', () async {
      List<Step> cut(String id) =>
          road(id, before: 1, after: 1, speed: 8).toList();
      await wake();
      const west = [
        (lat: 45.5440931, lon: 13.7337955, heading: 200.0),
        (lat: 45.5440100, lon: 13.7338200, heading: 165.0),
        (lat: 45.5439300, lon: 13.7338900, heading: 145.0),
      ];
      await drive([
        ...road(_ferrarska, before: 300, after: 1, speed: 8),
        ...west,
        ...cut(_ferrarskaBack),
        ...road(
          _ferrarskaBack,
          before: 1,
          after: 500,
          speed: 8,
        ).skip(cut(_ferrarskaBack).length),
      ], speed: 8);
      expect(s.history.records.map((r) => r.sectionId).toSet(), {
        _ferrarska,
        _ferrarskaBack,
      });
      expect(port.promoted, ['Ferrarska ulica'], reason: 'one drive');
      expect(port.ended, ['completed']);
    });
  });

  test('a wake that leads nowhere is ended', () async {
    await wake();
    await drive([nowhere]);
    expect(port.ended, ['far']);
    expect(port.promoted, isEmpty);
    expect(s.active, isFalse);
  });

  test('a refused promotion ends the wake without an alert', () async {
    port.refusePromotion = true;
    await wake();
    await drive([nearLogatec]);
    expect(port.ended, ['failed']);
    expect(port.alerts, isEmpty);
  });

  test('a drive adopted after a restart still ends by itself', () async {
    port.values.addAll({'mode': 'automatic', 'running': true});
    await s.refresh();
    await drive(List.filled(302, nowhere));
    expect(port.ended, ['idle']);
  });

  Future<void> pumpApp(WidgetTester t, TrackingPort app) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(414, 896);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(TempoApp(port: app, locale: const Locale('en')));
    await t.pumpAndSettle();
  }

  testWidgets('a wake during startup still alerts', (t) async {
    SharedPreferences.setMockInitialValues({
      'pref_onboarding_done': true,
      'tempoAlerts': true,
    });
    final waking = _WakingPort();
    addTearDown(waking.controller.close);
    waking.values.addAll({'permission': 'granted', 'notifications': true});
    waking.wake();
    await pumpApp(t, waking);
    expect(waking.promoted, ['Logatec – Vrhnika']);
    expect(waking.alerts, ['autoStart']);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a waiting wake leaves the app usable', (t) async {
    SharedPreferences.setMockInitialValues({'pref_onboarding_done': true});
    final waiting = FakeTrackingPort();
    addTearDown(waiting.controller.close);
    waiting.values['permission'] = 'granted';
    waiting.wake();
    await pumpApp(t, waiting);
    expect(find.text('Start drive'), findsOneWidget);
    expect(find.text('Stop checking'), findsOneWidget);
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    expect(find.text('Automatic start'), findsWidgets);
    expect(find.text('Stop checking'), findsNothing);
    await t.tap(find.byTooltip('Drive'));
    await t.pumpAndSettle();
    await t.tap(find.text('Stop checking'));
    await t.pumpAndSettle();
    expect(waiting.ended, ['user']);
    expect(find.text('Stop checking'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('an automatic drive is labelled as one', (t) async {
    SharedPreferences.setMockInitialValues({'pref_onboarding_done': true});
    final running = FakeTrackingPort();
    addTearDown(running.controller.close);
    running.values.addAll({
      'permission': 'granted',
      'mode': 'automatic',
      'running': true,
    });
    await pumpApp(t, running);
    expect(find.text('Automatic drive'), findsOneWidget);
    expect(find.text('Stop drive'), findsOneWidget);
    expect(find.text('Manual drive'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
