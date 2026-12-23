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
  bool tunnels = false,
  double north = 0,
}) => RoadSection(
  id: 'demo-$start',
  polyline: [point(start - 200, north), point(start + length + 200, north)],
  entry: Gate(point(start, north - 10), point(start, north + 10)),
  exit: Gate(
    point(start + length, north - 10),
    point(start + length, north + 10),
  ),
  lengthMeters: length,
  limitKmh: limit,
  unambiguous: closed,
  hasTunnels: tunnels,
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
  for (final (label, bad) in <(String, PositionFix)>[
    ('bad accuracy', fix(35, 3, accuracy: 18)),
    ('bad accuracy with no course', fix(35, 3, accuracy: 18, heading: -1)),
    ('unavailable speed', fix(35, 3, speed: -1)),
    ('weak projection', fix(35, 3, y: 13, accuracy: 6)),
  ]) {
    test('preserves entry time and warning hysteresis after $label', () {
      final e = SectionEngine([track()]);
      e.add(fix(-10, 0));
      e.add(fix(10, 1));
      expect(e.add(fix(25, 2, speed: 30)).alert, 'warning');
      final degraded = e.add(bad);
      expect(degraded.phase, SectionPhase.degraded);
      expect(degraded.averageKmh, isNull);
      expect(degraded.alert, isNull);
      expect(degraded.currentKmh, bad.speedMps < 0 ? null : 72);
      final resumed = e.add(fix(50, 4, speed: 27));
      expect(resumed.phase, SectionPhase.warning);
      expect(resumed.alert, isNull);
      expect(resumed.elapsedSeconds, closeTo(3.5, 0.001));
      expect(resumed.averageKmh, closeTo(3.6 * 50 / 3.5, 0.01));
      expect(e.add(fix(85, 5)).phase, SectionPhase.measuring);
      expect(e.add(fix(115, 6)).elapsedSeconds, closeTo(5, 0.001));
    });
  }

  test('an entered section accepts an outer-lane fix near a vertex', () {
    final e = SectionEngine([
      RoadSection(
        id: 'outer-lane',
        polyline: [point(-200), point(40), point(43), point(300)],
        entry: gate(0),
        exit: gate(100),
        lengthMeters: 100,
      ),
    ]);
    e.add(fix(-10, 0));
    e.add(fix(10, 1));
    expect(e.add(fix(41, 2, y: 6, accuracy: 10)).averageKmh, isNotNull);
    e.add(fix(80, 3));
    expect(e.add(fix(110, 4)).phase, SectionPhase.completed);
  });

  test('the exit accepts the same lane offset as the section itself', () {
    final engine = SectionEngine([track()]);
    engine.add(fix(-10, 0));
    expect(engine.add(fix(10, 1)).alert, 'enter');
    expect(engine.add(fix(90, 5, y: 5, accuracy: 10)).averageKmh, isNotNull);
    final done = engine.add(fix(110, 6, y: 5, accuracy: 10));
    expect(done.phase, SectionPhase.completed);
    expect(done.averageKmh, closeTo(72, .1));
  });

  test('a slow exit waits until the movement exceeds the GPS error', () {
    final engine = SectionEngine([track()]);
    engine.add(fix(-10, 0));
    engine.add(fix(10, 1));
    engine.add(fix(96, 5, accuracy: 10));
    final pending = engine.add(fix(104, 6, accuracy: 10, speed: 8));
    expect(pending.phase, SectionPhase.degraded);
    expect(pending.averageKmh, isNull);
    final done = engine.add(fix(112, 7, accuracy: 10, speed: 8));
    expect(done.phase, SectionPhase.completed);
    // Entry at 0.5 s, exit interpolated a quarter of the way from 5 s to 7 s.
    expect(done.elapsedSeconds, closeTo(5, .01));
  });

  test('a slow exit that never clears the GPS error gives no result', () {
    final engine = SectionEngine([track()]);
    engine.add(fix(-10, 0));
    engine.add(fix(10, 1));
    engine.add(fix(96, 5, accuracy: 10));
    final after = [
      for (var i = 6; i < 14; i++)
        engine.add(fix(104, i, accuracy: 10, speed: 0)),
    ];
    expect(after.any((r) => r.phase == SectionPhase.completed), isFalse);
    expect(after.any((r) => r.averageKmh != null), isFalse);
  });

  test('the outer-lane allowance does not create an entry', () {
    final e = SectionEngine([track()]);
    e.add(fix(-10, 0));
    expect(e.add(fix(10, 1, y: 6, accuracy: 10)).alert, isNull);
    expect(e.add(fix(40, 2)).phase, SectionPhase.missedEntry);
  });

  test('repeated bad fixes cannot extend the four-second grace window', () {
    for (final closed in [false, true]) {
      final e = SectionEngine([track(closed: closed)]);
      e.add(fix(-10, 0));
      e.add(fix(10, 1));
      for (var second = 2; second <= 6; second++) {
        expect(e.add(fix(20, second, accuracy: 18)).averageKmh, isNull);
      }
      expect(e.add(fix(70, 7)).phase, SectionPhase.missedEntry);
      expect(e.add(fix(110, 8)).alert, isNull);
    }
  });

  test('the last trusted fix allows recovery at four seconds exactly', () {
    final e = SectionEngine([track()]);
    e.add(fix(-10, 0));
    e.add(fix(10, 1));
    e.add(fix(20, 2, accuracy: 18));
    expect(e.add(fix(70, 5)).elapsedSeconds, closeTo(4.5, 0.001));
  });

  test('exit at the first trustworthy fix after degradation is discarded', () {
    for (final exit in [100.0, 110.0]) {
      final e = SectionEngine([track()]);
      e.add(fix(-10, 0));
      e.add(fix(10, 1));
      e.add(fix(75, 2));
      e.add(fix(95, 3, accuracy: 18));
      final result = e.add(fix(exit, 4));
      expect(result.phase, SectionPhase.degraded);
      expect(result.averageKmh, isNull);
      expect(result.alert, isNull);
      expect(e.add(fix(115, 5)).phase, SectionPhase.idle);
    }
  });

  for (final (label, invalid) in <(String, PositionFix)>[
    ('reverse heading', fix(35, 3, heading: 270)),
    ('ramp heading', fix(35, 3, y: 6, heading: 0)),
    ('parallel road', fix(35, 3, y: 20)),
    ('departure with unavailable speed', fix(35, 3, y: 35, speed: -1)),
    ('impossible progress', fix(300, 3)),
    ('clock regression', fix(35, 2)),
  ]) {
    test('$label invalidates an entered section', () {
      final e = SectionEngine([track()]);
      e.add(fix(-10, 0));
      e.add(fix(10, 1));
      e.add(fix(25, 2));
      expect(e.add(invalid).phase, SectionPhase.degraded);
      expect(e.add(fix(70, 4)).phase, SectionPhase.missedEntry);
      expect(e.add(fix(110, 5)).alert, isNull);
    });
  }

  test('a second interior route can compete without a strict match', () {
    final e = SectionEngine([track(), track(start: 5, north: 12)]);
    e.add(fix(-10, 0));
    expect(e.add(fix(10, 1)).alert, 'enter');
    expect(e.add(fix(40, 2, y: 6, accuracy: 10)).reason, 'ambiguous');
    expect(e.add(fix(75, 3)).phase, SectionPhase.missedEntry);
    expect(e.add(fix(110, 4)).alert, isNull);
  });

  for (final (label, bad) in [
    ('departure', fix(60, 3, y: 35, accuracy: 13)),
    ('reverse course', fix(40, 3, heading: 270, accuracy: 13)),
    ('impossible progress', fix(240, 3, accuracy: 13)),
  ]) {
    test('a coarse fix can invalidate a credible $label', () {
      final e = SectionEngine([track()]);
      e.add(fix(-10, 0));
      e.add(fix(10, 1));
      e.add(fix(40, 2));
      expect(e.add(bad).phase, SectionPhase.degraded);
      expect(e.add(fix(80, 4)).phase, SectionPhase.missedEntry);
      expect(e.add(fix(110, 5)).alert, isNull);
    });
  }

  test('a nearby return leg invalidates an ambiguous active projection', () {
    final e = SectionEngine([
      RoadSection(
        id: 'nearby-return',
        polyline: [
          point(-100),
          point(100),
          point(130, 30),
          point(145, 30),
          point(-80, 13),
          point(145, 13),
        ],
        entry: gate(0),
        exit: Gate(point(90, 11), point(90, 15)),
        lengthMeters: 553,
      ),
    ]);
    e.add(fix(-10, 0));
    expect(e.add(fix(10, 1)).alert, 'enter');
    expect(e.add(fix(35, 2, y: 6, accuracy: 10)).reason, 'ambiguous');
    expect(e.add(fix(60, 3)).phase, SectionPhase.missedEntry);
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
  group('closed road with tunnels', () {
    // 20 m/s from -10 m: the entry is crossed 0.5 s into the drive.
    PositionFix drive(int second, {double accuracy = 3, double y = 0}) =>
        fix(20.0 * second - 10, second, accuracy: accuracy, y: y);
    SectionEngine tunnel({double length = 6000, bool closed = true}) =>
        SectionEngine([track(length: length, closed: closed, tunnels: true)]);
    void enter(SectionEngine e) {
      e.add(drive(0));
      expect(e.add(drive(1)).alert, 'enter');
      expect(e.add(drive(2)).averageKmh, isNotNull);
    }

    SectionReading finish(SectionEngine e, int from, double length) {
      var last = e.add(drive(from));
      for (var second = from + 1; second <= length / 20 + 2; second++) {
        final reading = e.add(drive(second));
        if (reading.phase == SectionPhase.completed) return reading;
        last = reading;
      }
      return last;
    }

    test('inaccurate fixes inside a tunnel keep the original entry time', () {
      final e = tunnel(length: 4000);
      enter(e);
      for (var second = 3; second <= 150; second++) {
        final reading = e.add(drive(second, accuracy: 40));
        expect(reading.averageKmh, isNull);
        expect(reading.alert, isNull);
      }
      final result = finish(e, 151, 4000);
      expect(result.phase, SectionPhase.completed);
      expect(result.averageKmh, closeTo(72, 0.1));
      expect(result.elapsedSeconds, closeTo(200, 0.1));
    });

    for (final (label, resume) in [('200 s', 202), ('300 s', 302)]) {
      test('a $label tunnel gap resumes', () {
        final e = tunnel(length: 8000);
        enter(e);
        final result = finish(e, resume, 8000);
        expect(result.phase, SectionPhase.completed);
        expect(result.averageKmh, closeTo(72, 0.1));
      });
    }

    test('a 301 s gap cancels', () {
      final e = tunnel(length: 8000);
      enter(e);
      expect(finish(e, 303, 8000).phase, isNot(SectionPhase.completed));
    });

    test('a coarse fix that cannot be on the route cancels', () {
      final e = tunnel(length: 4000);
      enter(e);
      e.add(drive(20, accuracy: 40, y: 500));
      expect(finish(e, 40, 4000).phase, isNot(SectionPhase.completed));
    });

    for (final (label, speed, heading) in [
      ('speed', -1.0, 90.0),
      ('course', 20.0, -1.0),
    ]) {
      test('a first fix out of a tunnel without $label keeps the timer', () {
        final e = tunnel(length: 8000);
        enter(e);
        final odd = e.add(fix(2990, 150, speed: speed, heading: heading));
        expect(odd.averageKmh, isNull);
        final result = finish(e, 151, 8000);
        expect(result.phase, SectionPhase.completed);
        expect(result.averageKmh, closeTo(72, 0.1));
      });
    }

    test('an incomplete fix off the route cancels', () {
      final e = tunnel(length: 8000);
      enter(e);
      e.add(fix(2990, 150, y: 500, heading: -1));
      expect(finish(e, 151, 8000).phase, isNot(SectionPhase.completed));
    });

    test('a coarse fix with a wrong course keeps the timer', () {
      final e = tunnel(length: 4000);
      enter(e);
      e.add(fix(1990, 100, accuracy: 60, heading: 200));
      final result = finish(e, 101, 4000);
      expect(result.phase, SectionPhase.completed);
      expect(result.averageKmh, closeTo(72, 0.1));
    });

    test('a tunnel that can be left keeps the strict rules', () {
      final e = tunnel(length: 4000, closed: false);
      enter(e);
      e.add(drive(10, accuracy: 40));
      expect(finish(e, 20, 4000).phase, isNot(SectionPhase.completed));
    });

    test('sections without tunnels keep the 120 s rule', () {
      final e = SectionEngine([track(length: 6000, closed: true)]);
      enter(e);
      expect(finish(e, 123, 6000).phase, isNot(SectionPhase.completed));
    });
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
