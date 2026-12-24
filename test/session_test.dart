import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/domain/section_engine.dart';
import 'package:sekcijsko_merjenje/tracking/session.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_tracking_port.dart';

class _Fault extends FakeTrackingPort {
  @override
  Future<Access> snapshot() async {
    if (starts > 0) throw PlatformException(code: 'interrupted');
    return super.snapshot();
  }
}

class _PermissionPort extends FakeTrackingPort {
  final prompted = Completer<void>();
  final reply = Completer<String>();

  @override
  Future<Object?> request(String method) async {
    await super.request(method);
    if (method != 'requestPermission') return null;
    prompted.complete();
    return reply.future;
  }
}

TrackingEvent fix(int seq, {int age = 0, String id = 'local'}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return TrackingEvent.decode({
    'version': 1,
    'kind': 'fix',
    'source': 'manual',
    'sessionId': id,
    'sequence': seq,
    'timestampMs': now - age,
    'receivedMs': now,
    'monotonicMs': now - age,
    'latitude': 0,
    'longitude': -150,
    'accuracyMeters': 4,
    'speedMps': 20,
    'headingDeg': 90,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeTrackingPort port;
  late Session s;
  setUp(() async {
    port = FakeTrackingPort();
    port.values.addAll({'permission': 'granted', 'notifications': true});
    s = Session(port);
    await s.init();
  });
  tearDown(() async {
    s.dispose();
    await port.controller.close();
  });
  test('unknown event versions and missing sensor timestamps fail closed', () {
    expect(() => TrackingEvent.decode({'version': 2}), throwsFormatException);
    expect(
      () => TrackingEvent.decode({
        'version': 1,
        'sessionId': 's',
        'source': 'manual',
        'sequence': 1,
        'latitude': 0,
        'longitude': 0,
      }),
      throwsFormatException,
    );
    expect(
      () => TrackingEvent.decode({
        'version': 1,
        'sessionId': 's',
        'source': 'manual',
        'sequence': 1,
        'latitude': double.nan,
      }),
      throwsFormatException,
    );
  });
  test('a failed post-start snapshot compensates with native stop', () async {
    final fault = _Fault()..values['permission'] = 'granted';
    final trip = Session(fault);
    addTearDown(trip.dispose);
    await trip.init();
    await trip.manual();
    expect(fault.stops, 1);
    expect(trip.running, isFalse);
    expect(trip.issue, Issue.unavailable);
  });

  for (final grantBeforeTimeoutReply in [false, true]) {
    test('permission timeout releases start and never starts on a late grant '
        '(grant before timeout reply: $grantBeforeTimeoutReply)', () async {
      final device = _PermissionPort();
      final trip = Session(device);
      addTearDown(device.controller.close);
      addTearDown(trip.dispose);
      await trip.init();
      final attempted = trip.manual();
      await device.prompted.future;
      expect(trip.busy, isTrue);
      expect(device.starts, 0);

      void grant() {
        device.values['permission'] = 'granted';
        device.controller.add(
          TrackingEvent.decode({'version': 1, 'kind': 'authorizationChanged'}),
        );
      }

      if (grantBeforeTimeoutReply) grant();
      device.reply.complete('timeout');
      await attempted;
      if (!grantBeforeTimeoutReply) {
        expect(trip.busy, isFalse);
        expect(trip.issue, Issue.locationTimeout);
        grant();
      }
      await Future<void>.delayed(Duration.zero);
      expect(trip.busy, isFalse);
      expect(trip.access.precise, isTrue);
      expect(trip.issue, isNull);
      expect(device.starts, 0);

      await trip.manual();
      expect(device.starts, 1);
      expect(device.requests, ['requestPermission']);
    });
  }

  for (final permission in ['deniedForever', 'approximate']) {
    test(
      'first location response $permission leaves the drive stopped',
      () async {
        final device = _PermissionPort();
        final trip = Session(device);
        addTearDown(device.controller.close);
        addTearDown(trip.dispose);
        await trip.init();
        final attempted = trip.manual();
        await device.prompted.future;
        device.values['permission'] = permission;
        device.reply.complete(permission);
        await attempted;
        expect(trip.busy, isFalse);
        expect(trip.access.permission, permission);
        expect(device.starts, 0);
        expect(
          trip.issue,
          permission == 'approximate' ? Issue.approximate : Issue.denied,
        );
      },
    );
  }
  test('recovered and duplicate events never double count or notify', () async {
    port.queue.add(fix(1));
    await s.manual();
    expect(s.reading.currentKmh, 72);
    final lines = s.log.length;
    port.controller.add(port.queue.first);
    expect(s.log.length, lines);
    port.controller.add(fix(2, age: 4000));
    expect(s.reading.phase, SectionPhase.degraded);
    expect(s.reading.averageKmh, isNull);
    expect(port.alerts, isEmpty);
    port.values['running'] = false;
    port.controller.add(TrackingEvent('local', 3, 'manual', null));
    await Future<void>.delayed(Duration.zero);
    expect(s.running, isFalse);
    expect(s.reading.currentKmh, isNull);
  });
  Future<ManualSectionReplay> startSection({
    bool measurementEnabled = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final replay = ManualSectionReplay(measurementEnabled: measurementEnabled);
    s.catalog = [replay.section];
    await s.history.load();
    await s.enableAlerts(true);
    await s.manual();
    return replay;
  }

  test(
    'a paused direction keeps GPS speed without alerts or history',
    () async {
      final replay = await startSection(measurementEnabled: false);
      for (final (sequence, meters, elapsed) in [
        (1, -10.0, 0),
        (2, 10.0, 500),
        (3, 40.0, 1300),
        (4, 105.0, 2600),
      ]) {
        port.controller.add(replay.fix(sequence, meters, elapsed));
        expect(s.displayCurrentKmh, 72);
        expect(s.reading.averageKmh, isNull);
      }
      expect(port.alerts, isEmpty);
      expect(s.history.records, isEmpty);
    },
  );

  test(
    'manual drive resumes after a bad fix and saves one history record',
    () async {
      final replay = await startSection();
      void feed(TrackingEvent e) => port.controller.add(e);
      feed(replay.fix(1, -10, 0));
      feed(replay.fix(2, 10, 500));
      feed(replay.fix(3, 40, 1300));
      feed(replay.fix(4, 55, 1700, accuracy: 18));
      expect(s.reading.phase, SectionPhase.degraded);
      expect(s.reading.averageKmh, isNull);
      expect(s.displayCurrentKmh, 72);
      expect(port.alerts, ['enter', 'warning']);

      feed(replay.fix(5, 72, 2100, north: 6, accuracy: 10));
      expect(s.reading.elapsedSeconds, closeTo(1.85, 0.001));
      expect(s.reading.phase, SectionPhase.warning);
      final exit = replay.fix(6, 105, 2600);
      feed(exit);
      expect(s.reading.phase, SectionPhase.completed);
      expect(s.reading.elapsedSeconds, closeTo(2.274, 0.001));
      feed(exit);
      port.queue.add(exit);
      await s.refresh();
      expect(port.alerts, ['enter', 'warning', 'exit']);
      await s.history.load();
      expect(s.history.records, hasLength(1));
      expect(s.history.records.single.sectionId, replay.section.id);
    },
  );

  for (final missedEntry in [true, false]) {
    test(
      'a missing event at the ${missedEntry ? 'entry' : 'exit'} gate discards the result',
      () async {
        final replay = await startSection();
        port.controller.add(replay.fix(1, -10, 0));
        port.controller.add(replay.fix(missedEntry ? 3 : 2, 10, 500));
        expect(
          s.reading.phase,
          missedEntry ? SectionPhase.missedEntry : SectionPhase.measuring,
        );
        port.controller.add(replay.fix(missedEntry ? 4 : 3, 65, 1500));
        port.controller.add(replay.fix(5, 105, 2400));
        expect(s.reading.averageKmh, isNull);
        expect(port.alerts, isNot(contains('exit')));
        expect(s.history.records, isEmpty);
      },
    );
  }

  test(
    'an ordered late fix blocks an exit recovered from the native queue',
    () async {
      final replay = await startSection();
      port.controller.add(replay.fix(1, -10, 0));
      port.controller.add(replay.fix(2, 10, 500));
      port.controller.add(replay.fix(3, 75, 1500));
      final late = replay.fix(4, 92, 1750);
      final now = DateTime.now().millisecondsSinceEpoch;
      final waitMs = late.fix!.timestampMs + 3020 - now;
      if (waitMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: waitMs));
      }
      port.controller.add(late);
      expect(s.reading.reason, 'late');
      expect(s.displayCurrentKmh, isNull);
      final elapsed = DateTime.now().millisecondsSinceEpoch - replay.startMs;
      port.queue.add(replay.fix(5, 105, elapsed));
      await s.refresh();
      expect(s.reading.phase, SectionPhase.degraded);
      expect(s.reading.averageKmh, isNull);
      expect(port.alerts, isNot(contains('exit')));
      expect(s.history.records, isEmpty);
    },
  );

  test(
    'watchdog blocks an exit even within the sensor-time grace window',
    () async {
      final replay = await startSection();
      port.controller.add(replay.fix(1, -10, 0));
      port.controller.add(replay.fix(2, 10, 500));
      port.controller.add(replay.fix(3, 75, 2700));
      await Future<void>.delayed(const Duration(milliseconds: 4100));
      expect(s.reading.reason, 'timeout');
      port.controller.add(replay.fix(4, 105, 6500));
      expect(s.reading.phase, SectionPhase.degraded);
      expect(s.reading.averageKmh, isNull);
      expect(port.alerts, isNot(contains('exit')));
      expect(s.history.records, isEmpty);
    },
  );

  test(
    'competing sections never generate a manual-drive history record',
    () async {
      final replay = await startSection();
      await s.stop();
      s.catalog = [replay.section, ManualSectionReplay().section];
      await s.manual();
      port.controller.add(replay.fix(1, -10, 0));
      port.controller.add(replay.fix(2, 10, 500));
      expect(s.reading.reason, 'ambiguous');
      port.controller.add(replay.fix(3, 65, 1500));
      port.controller.add(replay.fix(4, 105, 2400));
      expect(s.history.records, isEmpty);
      expect(port.alerts, isEmpty);
    },
  );

  test('running without fixes loses its speed and remains stoppable', () async {
    await s.manual();
    port.controller.add(fix(1));
    await Future<void>.delayed(const Duration(milliseconds: 4100));
    expect(s.reading.currentKmh, isNull);
    expect(s.reading.phase, SectionPhase.degraded);
    await s.stop();
    expect(s.running, isFalse);
  });
  test(
    'armed warning needs a fresh non-replayed event in the background',
    () async {
      await s.enableAlerts(true);
      await s.manual();
      await s.armProbe();
      expect(s.armed, isTrue);
      port.controller.add(fix(1));
      expect(port.alerts, isEmpty);
      s.hidden = true;
      port.queue.add(fix(2));
      await s.refresh();
      port.controller.add(fix(3, age: 5000));
      expect(port.alerts, isEmpty);
      port.controller.add(fix(4));
      port.controller.add(fix(5));
      expect(port.alerts, ['warning']);
      expect(s.reading.averageKmh, isNull);
      expect(s.armed, isFalse);
    },
  );
  test(
    'diagnostics retain at most 200 sanitized entries and can be cleared',
    () async {
      await s.manual();
      for (var i = 1; i <= 220; i++) {
        port.controller.add(fix(i));
      }
      expect(s.log.length, 200);
      for (final text in ['-150', 'local', 'latitude', 'longitude']) {
        expect(s.log.join(), isNot(contains(text)));
      }
      s.clear();
      expect(s.log, isEmpty);
    },
  );
  test('catalog ships four verified and three test directional geometries', () {
    final raw = File('assets/data/catalog.json').readAsStringSync();
    final sections = SectionCatalog.parse(raw);
    const paused = {'a2-grosuplje-visnja-gora-nm'};
    expect(sections, hasLength(7));
    expect(
      sections.where((s) => !s.measurementEnabled).map((s) => s.id).toSet(),
      paused,
    );
    expect(
      sections.map((s) => s.id),
      containsAll([
        'a1-podmilj-locica-mb',
        'a1-logatec-vrhnika-lj',
        'a2-brod-vodice-kr',
        'a2-grosuplje-visnja-gora-nm',
      ]),
    );
    const internalTests = {
      'test-koper-ferrarska',
      'test-koper-ferrarska-nazaj',
      'test-ankaran-soncni-park-center',
    };
    for (final s in sections.where((s) => !internalTests.contains(s.id))) {
      expect(s.lengthMeters, greaterThan(4000));
      expect(s.limitKmh, anyOf(100.0, 130.0));
      expect(s.highway, anyOf('A1', 'A2'));
      expect(s.name, isNotEmpty);
      expect(s.direction, isNotEmpty);
      expect(s.approach, isNotNull, reason: '${s.id} approach');
      expect(s.approach!.sectionId, s.id);
    }

    final decoded = jsonDecode(raw) as Map<String, Object?>;
    expect(decoded['status'], 'partially_verified');

    List<SectionReading> replay(List<GeoPoint> points) {
      final engine = SectionEngine(sections);
      const speed = 35.0;
      const stepMeters = 28.0;
      const metersPerDegree = math.pi * 6371000 / 180;
      final readings = <SectionReading>[];
      var offset = 0.0;
      var next = 0.0;
      for (var i = 1; i < points.length; i++) {
        final a = points[i - 1];
        final b = points[i];
        final dy = (b.latitude - a.latitude) * metersPerDegree;
        final dx =
            (b.longitude - a.longitude) *
            metersPerDegree *
            math.cos(a.latitude * math.pi / 180);
        final length = math.sqrt(dx * dx + dy * dy);
        final heading = (math.atan2(dx, dy) * 180 / math.pi + 360) % 360;
        while (next < offset + length) {
          final fraction = (next - offset) / length;
          final sensorMs = (next / speed * 1000).round();
          readings.add(
            engine.add(
              PositionFix(
                latitude: a.latitude + fraction * (b.latitude - a.latitude),
                longitude: a.longitude + fraction * (b.longitude - a.longitude),
                speedMps: speed,
                headingDeg: heading,
                accuracyMeters: 3,
                timestampMs: 1000000 + sensorMs,
                receivedMs: 1000020 + sensorMs,
                monotonicMs: sensorMs,
              ),
            ),
          );
          next += stepMeters;
        }
        offset += length;
      }
      return readings;
    }

    final rawSections = decoded['sections']! as List<Object?>;
    final verified = rawSections.cast<Map<String, Object?>>().where(
      (s) => !internalTests.contains(s['id']),
    );
    for (final section in verified) {
      final approach = section['approach']! as Map<String, Object?>;
      final target = (approach['target']! as List<Object?>).cast<num>();
      final regions = (approach['regions']! as List<Object?>)
          .cast<Map<String, Object?>>();
      expect(regions.map((r) => r['id']), ['far', 'near']);
      for (final region in regions) {
        expect(region['radiusMeters']! as num, greaterThanOrEqualTo(2500));
      }
      final near = (regions.last['center']! as List<Object?>).cast<num>();
      const perDegree = math.pi * 6371000 / 180;
      final north = (target[0] - near[0]) * perDegree;
      final east =
          (target[1] - near[1]) * perDegree * math.cos(near[0] * math.pi / 180);
      expect(
        math.sqrt(north * north + east * east),
        lessThan(regions.last['radiusMeters']! as num),
        reason: '${section['id']} near region holds the target',
      );
      final id = section['id'];
      final points = (section['polyline']! as List<Object?>).map((value) {
        final coords = (value! as List<Object?>).cast<num>();
        return GeoPoint(coords[0].toDouble(), coords[1].toDouble());
      }).toList();
      final forward = replay(points);
      final reverse = replay(points.reversed.toList());
      expect(
        reverse.every((r) => r.alert == null && r.averageKmh == null),
        isTrue,
        reason: '$id against traffic',
      );
      if (paused.contains(id)) {
        expect(
          [...forward, ...reverse].every(
            (r) =>
                r.currentKmh == 126 && r.averageKmh == null && r.alert == null,
          ),
          isTrue,
          reason: '$id GPS speed only',
        );
        continue;
      }
      expect(
        forward.map((r) => r.phase),
        contains(SectionPhase.approaching),
        reason: '$id approach',
      );
      expect(
        forward.where((r) => r.alert == 'enter'),
        hasLength(1),
        reason: '$id entry',
      );
      final results = forward.where((r) => r.phase == SectionPhase.completed);
      expect(results, hasLength(1), reason: '$id completion');
      expect(results.single.sectionId, id);
      expect(results.single.averageKmh, closeTo(126, 6), reason: '$id average');
    }
    final manifest = File('pubspec.yaml').readAsStringSync();
    expect(manifest, isNot(contains('slovenia_sections.json')));
    expect(manifest, isNot(contains('assets/gpx/')));
  });
  for (final (id, wakes) in [
    ('test-koper-ferrarska', true),
    ('test-koper-ferrarska-nazaj', true),
    ('test-ankaran-soncni-park-center', true),
  ]) {
    test('$id measures one way with the shown offset', () {
      final section = SectionCatalog.parse(
        File('assets/data/catalog.json').readAsStringSync(),
      ).firstWhere((s) => s.id == id);
      expect(section.approach != null, wakes);
      expect(section.measurementEnabled, isTrue);
      final raw =
          jsonDecode(File('assets/data/catalog.json').readAsStringSync())
              as Map<String, Object?>;
      final line =
          (raw['sections']! as List<Object?>)
                  .cast<Map<String, Object?>>()
                  .firstWhere((s) => s['id'] == section.id)['polyline']!
              as List<Object?>;
      final points = [
        for (final p in line) ((p! as List)[0] as num, (p as List)[1] as num),
      ];
      const perDegree = math.pi * 6371000 / 180;
      const speed = 11.0;
      final engine = SectionEngine([section], offsetKmh: speedOffsetKmh);
      final readings = <SectionReading>[];
      final gate = ApproachGate([?section.approach]);
      var startedBeforeEntry = false;
      var offset = 0.0;
      var next = 0.0;
      for (var i = 1; i < points.length; i++) {
        final a = points[i - 1];
        final b = points[i];
        final north = (b.$1 - a.$1) * perDegree;
        final east = (b.$2 - a.$2) * perDegree * math.cos(a.$1 * math.pi / 180);
        final length = math.sqrt(north * north + east * east);
        while (next < offset + length) {
          final f = (next - offset) / length;
          final ms = (next / speed * 1000).round();
          final fix = PositionFix(
            latitude: a.$1 + f * (b.$1 - a.$1),
            longitude: a.$2 + f * (b.$2 - a.$2),
            speedMps: speed,
            headingDeg: (math.atan2(east, north) * 180 / math.pi + 360) % 360,
            accuracyMeters: 5,
            timestampMs: 1000000 + ms,
            receivedMs: 1000020 + ms,
            monotonicMs: ms,
          );
          if (wakes &&
              gate.add(fix).decision == ApproachDecision.start &&
              !readings.any((r) => r.alert == 'enter')) {
            startedBeforeEntry = true;
          }
          readings.add(engine.add(fix));
          next += speed;
        }
        offset += length;
      }
      final done = readings.singleWhere(
        (r) => r.phase == SectionPhase.completed,
      );
      expect(done.currentKmh, closeTo(speed * 3.6 + 2.5, .01));
      expect(done.averageKmh, closeTo(speed * 3.6 + 2.5, 1.5));
      expect(readings.where((r) => r.alert == 'enter'), hasLength(1));
      expect(done.sectionName, section.name);
      expect(startedBeforeEntry, wakes);
    });
  }
  test('the offset warns on the shown speed and leaves a standstill', () {
    SectionReading read(double speedMps) =>
        SectionEngine(const [], offsetKmh: speedOffsetKmh).add(
          PositionFix(
            latitude: 0,
            longitude: 0,
            speedMps: speedMps,
            headingDeg: 0,
            accuracyMeters: 5,
            timestampMs: 1000,
            receivedMs: 1000,
          ),
        );
    expect(read(0).currentKmh, 0);
    expect(read(20).currentKmh, 74.5);
  });
  test('shown speeds round down to .5 and up from .6', () {
    expect([50.1, 50.5, 50.59, 50.6, 50.9, 74.5].map(roundKmh), [
      50,
      50,
      50,
      51,
      51,
      74,
    ]);
  });
  test('a catalog approach is optional but never half read', () {
    final raw = File('assets/data/catalog.json').readAsStringSync();
    String edit(void Function(Map<String, Object?> section) change) {
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      final sections = (decoded['sections']! as List<Object?>)
          .cast<Map<String, Object?>>();
      change(sections.first);
      return jsonEncode(decoded);
    }

    final without = SectionCatalog.parse(edit((s) => s.remove('approach')));
    expect(without.first.approach, isNull);
    for (final broken in <Object?>[
      {'headingDeg': 85},
      {
        'target': [46.2, 14.8],
        'headingDeg': 361,
      },
      {
        'target': [96.0, 14.8],
        'headingDeg': 85,
      },
    ]) {
      expect(
        () => SectionCatalog.parse(edit((s) => s['approach'] = broken)),
        throwsFormatException,
        reason: '$broken',
      );
    }
  });
  test(
    'no settings prompt loop for background denial or service disabled',
    () async {
      await s.automatic(true);
      expect(s.issue, Issue.background);
      await s.refresh();
      expect(port.requests, ['requestBackground']);
      port.values['permission'] = 'serviceDisabled';
      await s.manual();
      expect(s.issue, Issue.serviceDisabled);
      expect(port.starts, 0);
      await s.openSettings();
      expect(port.requests.last, 'openAppSettings');
    },
  );
}
