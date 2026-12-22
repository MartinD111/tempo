import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/domain/section_engine.dart';
import 'package:sekcijsko_merjenje/tracking/session.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';

import 'fake_tracking_port.dart';

class _Fault extends FakeTrackingPort {
  @override
  Future<Access> snapshot() async {
    if (starts > 0) throw PlatformException(code: 'interrupted');
    return super.snapshot();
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
  test('catalog ships 4 valid Slovenian DARS sections with accurate geometry', () {
    final raw = File('assets/data/catalog.json').readAsStringSync();
    final sections = SectionCatalog.parse(raw);
    expect(sections, hasLength(4));
    expect(
      sections.map((s) => s.id),
      containsAll([
        'a1-podmilj-locica-mb',
        'a1-logatec-vrhnika-lj',
        'a2-brod-vodice-kr',
        'a2-grosuplje-visnja-gora-nm',
      ]),
    );
    for (final s in sections) {
      expect(s.lengthMeters, greaterThan(4000));
      expect(s.limitKmh, anyOf(100.0, 130.0));
      expect(s.highway, anyOf('A1', 'A2'));
      expect(s.name, isNotEmpty);
      expect(s.direction, isNotEmpty);
    }

    // Drive along raw polyline points of A1 Logatec–Vrhnika at ~126 km/h (35 m/s)
    // and confirm entry -> measuring -> completed, plus opposite direction rejected.
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    final rawSections = decoded['sections']! as List<Object?>;
    final lvRaw = rawSections
        .cast<Map<String, Object?>>()
        .firstWhere((m) => m['id'] == 'a1-logatec-vrhnika-lj');
    final pts = (lvRaw['polyline']! as List<Object?>)
        .map((p) => (p! as List<Object?>).cast<num>().map((n) => n.toDouble()).toList())
        .toList();

    double headingDeg(List<double> a, List<double> b) {
      final dLat = b[0] - a[0];
      final dLon = (b[1] - a[1]) * math.cos(a[0] * math.pi / 180);
      return (math.atan2(dLon, dLat) * 180 / math.pi + 360) % 360;
    }

    double distM(List<double> a, List<double> b) {
      const mPerDeg = math.pi * 6371000 / 180;
      final dx = (b[1] - a[1]) * mPerDeg * math.cos(a[0] * math.pi / 180);
      final dy = (b[0] - a[0]) * mPerDeg;
      return math.sqrt(dx * dx + dy * dy);
    }

    final engine = SectionEngine(sections);
    var tMs = 1000000;
    final phases = <SectionPhase>[];
    final alerts = <String>[];
    SectionReading? completed;
    for (var i = 0; i < pts.length; i++) {
      final prev = i == 0 ? pts[0] : pts[i - 1];
      final next = i == pts.length - 1 ? pts[i] : pts[i + 1];
      final dtMs = i == 0 ? 0 : (distM(prev, pts[i]) / 35.0 * 1000).round().clamp(50, 3500);
      tMs += dtMs;
      final r = engine.add(
        PositionFix(
          latitude: pts[i][0],
          longitude: pts[i][1],
          speedMps: 35.0,
          headingDeg: headingDeg(prev, next),
          accuracyMeters: 3.0,
          timestampMs: tMs,
          receivedMs: tMs + 20,
          monotonicMs: tMs - 1000000,
        ),
      );
      phases.add(r.phase);
      if (r.alert != null) alerts.add(r.alert!);
      if (r.phase == SectionPhase.completed) completed = r;
    }
    expect(phases, contains(SectionPhase.approaching));
    expect(phases, contains(SectionPhase.measuring));
    expect(completed, isNotNull);
    expect(completed!.sectionId, 'a1-logatec-vrhnika-lj');
    expect(completed.averageKmh!, closeTo(126, 6));
    expect(alerts, containsAll(['enter', 'exit']));
    final manifest = File('pubspec.yaml').readAsStringSync();
    expect(manifest, isNot(contains('slovenia_sections.json')));
    expect(manifest, isNot(contains('assets/gpx/')));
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
