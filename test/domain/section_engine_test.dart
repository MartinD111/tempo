import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/domain/section_engine.dart';

const degreesPerMeter = 180 / (pi * 6371000);

GeoPoint point(double east, [double north = 0]) =>
    GeoPoint(north * degreesPerMeter, east * degreesPerMeter);

Gate gate(double x) => Gate(point(x, -10), point(x, 10));

RoadSection track({
  double start = 0,
  double length = 100,
  double? limit = 100,
  bool closed = false,
}) => RoadSection(
  id: 'demo-$start',
  polyline: [point(start - 200), point(start + length + 200)],
  entry: gate(start),
  exit: gate(start + length),
  lengthMeters: length,
  limitKmh: limit,
  unambiguous: closed,
);

PositionFix fix(
  double x,
  int second, {
  double y = 0,
  double speed = 20,
  double heading = 90,
  double accuracy = 3,
  int delay = 50,
  int? mono,
}) => PositionFix(
  latitude: point(x, y).latitude,
  longitude: point(x, y).longitude,
  timestampMs: (10000 + second) * 1000,
  receivedMs: (10000 + second) * 1000 + delay,
  monotonicMs: mono,
  accuracyMeters: accuracy,
  headingDeg: heading,
  speedMps: speed,
);

void main() {
  test('no catalog never gives a real section result', () {
    final engine = SectionEngine(const []);
    expect(engine.add(fix(20, 1)).phase, SectionPhase.idle);
    expect(engine.add(fix(140, 5)).averageKmh, isNull);
  });
  test('10 km in 300 seconds uses sensor times, including stops', () {
    final engine = SectionEngine([track(length: 10000)]);
    final readings = [
      for (var i = -1; i <= 301; i++)
        engine.add(
          fix(
            i < 100
                ? 40.0 * i
                : i < 150
                ? 4000
                : 40.0 * (i - 50),
            i,
            speed: i >= 100 && i < 150 ? 0 : 40,
            delay: i.isEven ? 100 : 1500,
            mono: (i + 2) * 1000,
          ),
        ),
    ];
    expect(
      readings.singleWhere((r) => r.phase == SectionPhase.completed).averageKmh,
      closeTo(120, 1e-6),
    );
    expect(readings[145].averageKmh!, lessThan(readings[110].averageKmh!));
    expect(readings[145].currentKmh, 0);
  });
  test(
    'entry and exit interpolate independently, duplicate cannot re-alert',
    () {
      final e = SectionEngine([track()]);
      expect(e.add(fix(-10, 0)).phase, SectionPhase.approaching);
      expect(e.add(fix(10, 1)).alert, 'enter');
      expect(e.add(fix(10, 1)).alert, isNull);
      e.add(fix(40, 2));
      e.add(fix(70, 3));
      final result = e.add(fix(110, 4));
      expect(result.phase, SectionPhase.completed);
      expect(result.averageKmh, closeTo(360 / 3.25, 1e-6));
      expect(result.alert, 'exit');
      expect(e.add(fix(110, 4)).alert, isNull);
    },
  );
  test('two sections share one drive but reset timers', () {
    final engine = SectionEngine([track(), track(start: 140)]);
    final results = [
      for (var i = 0; i < 15; i++) engine.add(fix(20.0 * i - 10, i)),
    ].where((r) => r.phase == SectionPhase.completed);
    expect(results, hasLength(2));
    for (final r in results) {
      expect(r.averageKmh, closeTo(72, 1e-6));
    }
  });
  test('touching exit and next entry preserve both independent results', () {
    final engine = SectionEngine([track(), track(start: 100)]);
    final results = [
      for (var i = 0; i < 12; i++) engine.add(fix(20.0 * i - 10, i)),
    ].where((r) => r.phase == SectionPhase.completed);
    expect(results, hasLength(2));
    for (final r in results) {
      expect(r.averageKmh, closeTo(72, 1e-6));
    }
  });
  test('cannot choose between two coincident candidates', () {
    final e = SectionEngine([track(), track()]);
    e.add(fix(-10, 0));
    expect(e.add(fix(10, 1)).reason, 'ambiguous');
    expect(e.add(fix(60, 3)).averageKmh, isNull);
    expect(e.add(fix(110, 5)).averageKmh, isNull);
  });
  test('no valid gate crossing when stopped or creeping opposite to route', () {
    for (final speed in [0.0, 1.0]) {
      final e = SectionEngine([track()]);
      e.add(fix(-5, 0, speed: speed, heading: 270));
      expect(e.add(fix(5, 1, speed: speed, heading: 270)).alert, isNull);
    }
  });
  test('within corridor but outside finite gate segment', () {
    final e = SectionEngine([track()]);
    e.add(fix(-10, 0, y: 10.5));
    expect(e.add(fix(10, 1, y: 10.5)).alert, isNull);
  });
  test('calibrated distance follows a bend instead of endpoint chord', () {
    final bent = RoadSection(
      id: 'bend',
      polyline: [point(-50), point(50), point(50, 150)],
      entry: gate(0),
      exit: Gate(point(40, 100), point(60, 100)),
      lengthMeters: 150,
    );
    final e = SectionEngine([bent]);
    e.add(fix(-10, 0));
    e.add(fix(10, 1));
    e.add(fix(30, 2));
    e.add(fix(50, 3));
    e.add(fix(50, 4, y: 20, heading: 0));
    e.add(fix(50, 6, y: 60, heading: 0));
    final result = e.add(fix(50, 8, y: 100, heading: 0));
    expect(result.averageKmh, closeTo(72, 1e-5));
  });
  test('long interruption cannot synthesize a day-long average', () {
    final e = SectionEngine([track(closed: true)]);
    e.add(fix(-10, 0));
    e.add(fix(10, 1));
    e.add(fix(70, 86400));
    expect(e.add(fix(110, 86402)).averageKmh, isNull);
  });
  test('hysteresis includes current excess even below average limit', () {
    final engine = SectionEngine([track(length: 300)]);
    final readings = [
      for (final (i, speed) in [20, 20, 20, 29, 27, 29, 20, 30].indexed)
        engine.add(fix(20.0 * i - 10, i, speed: speed.toDouble())),
    ];
    expect(readings[3].averageKmh!, lessThan(100));
    expect(readings[3].phase, SectionPhase.warning);
    expect(readings[4].phase, SectionPhase.warning);
    expect(readings[6].phase, SectionPhase.measuring);
    expect(readings.where((r) => r.alert == 'warning'), hasLength(2));
  });
  test('missing limit yields no advice or warning', () {
    final e = SectionEngine([track(limit: null)]);
    e.add(fix(-10, 0));
    e.add(fix(10, 1));
    expect(e.add(fix(45, 2, speed: 35)).phase, SectionPhase.measuring);
  });
  test('late entry and premature exit suppress a final result', () {
    final e = SectionEngine([track()]);
    expect(e.add(fix(20, 1)).phase, SectionPhase.missedEntry);
    expect(e.add(fix(110, 4)).averageKmh, isNull);
    final drive = SectionEngine([track()]);
    drive.add(fix(-10, 0));
    drive.add(fix(10, 1));
    drive.add(fix(50, 2, y: 35));
    drive.add(fix(80, 3));
    expect(drive.add(fix(110, 4)).averageKmh, isNull);
  });
  test(
    'ambiguous tunnel cancels, closed tunnel can resume before verified exit',
    () {
      for (final closed in [false, true]) {
        final e = SectionEngine([track(length: 500, closed: closed)]);
        e.add(fix(-10, 0));
        e.add(fix(10, 1));
        final gap = e.add(fix(450, 23));
        expect(gap.phase, SectionPhase.degraded);
        expect(gap.averageKmh, isNull);
        e.add(fix(470, 24));
        final result = e.add(fix(510, 26));
        expect(result.phase == SectionPhase.completed, closed);
      }
    },
  );
  test('tunnel spanning a boundary cannot be guessed even on closed route', () {
    final e = SectionEngine([track(closed: true)]);
    e.add(fix(-10, 0));
    e.add(fix(10, 1));
    expect(e.add(fix(110, 6)).averageKmh, isNull);
  });
  for (final (reason, bad) in <(String, PositionFix)>[
    ('parallel', fix(10, 1, y: 20)),
    ('opposite', fix(10, 1, heading: 270)),
    ('stale', fix(10, 1, delay: 6000)),
    ('future', fix(10, 1, delay: -500)),
    ('clock reset', fix(10, -1, mono: 2000)),
    ('elapsed time reset', fix(10, 1, mono: 500)),
    ('wall jump', fix(10, 1, mono: 6000)),
    ('zero time', fix(10, 0)),
    ('low accuracy', fix(10, 1, accuracy: 35)),
    ('nonfinite', fix(10, 1, accuracy: double.nan)),
    ('implausible', fix(80, 1)),
    ('beyond gate', fix(10, 1, y: 24)),
  ]) {
    test('$reason cannot create a valid entry', () {
      final e = SectionEngine([track()]);
      e.add(fix(-10, 0, mono: bad.monotonicMs == null ? null : 1000));
      expect(e.add(bad).alert, isNull);
      e.add(fix(40, 2));
      e.add(fix(75, 3));
      expect(e.add(fix(110, 4)).averageKmh, isNull);
    });
  }
  test('6 km at 138. No speed credit, unsafe number, or division by zero', () {
    const t = 3.6 * 6000 / 138;
    expect(SectionMath.threshold(10000, 6000, t, 130), closeTo(119.6, 0.1));
    expect(SectionMath.conservative(10000, 6000, t, 130), 119);
    expect(SectionMath.conservative(10000, 6000, 170, 130), isNull);
    expect(SectionMath.conservative(10000, 9900, 220, 130), isNull);
    for (final seconds in [0.0, 36000 / 130, 300.0]) {
      expect(SectionMath.threshold(10000, 6000, seconds, 130), isNull);
    }
    expect(SectionMath.prediction(10000, 6000, t, 0), isNull);
    expect(SectionMath.prediction(10000, 6000, t, 138), closeTo(138, 1e-6));
  });
  test('malformed paths and missing gates are rejected', () {
    expect(
      () => RoadSection(
        id: 'bad',
        polyline: [point(0), point(100)],
        entry: gate(-20),
        exit: gate(90),
        lengthMeters: 110,
      ),
      throwsFormatException,
    );
    expect(() => track(length: 0), throwsFormatException);
  });
  test('packaged fictional GPX replay emits each transition once', () {
    final json = File('assets/demo/route.json').readAsStringSync();
    final gpx = File('assets/demo/drive.gpx').readAsStringSync();
    final demo = DemoRoute.parse(json, gpx);
    final engine = SectionEngine(demo.sections);
    final replay = demo.fixes.map(engine.add).toList();
    expect(replay.last.phase, SectionPhase.completed);
    expect(replay.map((r) => r.alert).nonNulls, ['enter', 'warning', 'exit']);
    expect(() => DemoRoute.parse('{}', gpx), throwsFormatException);
    expect(() => DemoRoute.parse(json, ''), throwsFormatException);
    final waypoints = gpx
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.startsWith('<wpt '));
    final trackPoints = gpx
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.startsWith('<trkpt '))
        .map((s) => s.replaceAll('trkpt', 'wpt'));
    expect(waypoints, orderedEquals(trackPoints));
  });
}
