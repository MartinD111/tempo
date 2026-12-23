import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/domain/section_engine.dart';

const degreesPerMeter = 180 / (pi * 6371000);

/// The target sits at the origin and is driven through heading east.
const target = ApproachTarget(
  sectionId: 'east',
  entry: GeoPoint(0, 0),
  headingDeg: 90,
);

PositionFix at(
  int second,
  double east, {
  double north = 0,
  double speed = 30,
  double heading = 90,
  double accuracy = 5,
}) => PositionFix(
  latitude: north * degreesPerMeter,
  longitude: east * degreesPerMeter,
  speedMps: speed,
  headingDeg: heading,
  accuracyMeters: accuracy,
  timestampMs: 1000000 + second * 1000,
  receivedMs: 1000000 + second * 1000,
  monotonicMs: second * 1000,
);

void main() {
  test('starts 700 m before the entry when driving toward it', () {
    final gate = ApproachGate([target]);
    for (var second = 0; second < 500; second++) {
      final east = -12000.0 + 30 * second;
      final result = gate.add(at(second, east));
      if (result.decision == ApproachDecision.start) {
        expect(east, inInclusiveRange(-700, -670));
        expect(result.sectionId, 'east');
        return;
      }
      expect(result.decision, ApproachDecision.keep, reason: 'at $east m');
    }
    fail('never started');
  });

  test('opposite direction at the portal never starts', () {
    final gate = ApproachGate([target]);
    for (var second = 0; second < 130; second++) {
      final result = gate.add(at(second, 2000.0 - 30 * second, heading: 270));
      expect(result.decision, isNot(ApproachDecision.start));
    }
  });

  test('too slow or without a heading never starts at the portal', () {
    final gate = ApproachGate([target]);
    expect(gate.add(at(0, -300, speed: 7)).decision, ApproachDecision.keep);
    expect(gate.add(at(1, -290, heading: -1)).decision, ApproachDecision.keep);
    expect(gate.add(at(2, -270)).decision, ApproachDecision.start);
  });

  test(
    'waits on slow local roads within 4 km, then starts after the on-ramp',
    () {
      final gate = ApproachGate([target]);
      var second = 0;
      for (; second < 360; second++) {
        // Back and forth 3 km out, never closing in on the portal.
        final north =
            (second % 100 < 50 ? second % 50 : 50 - second % 50) * 12.0;
        final result = gate.add(
          at(second, -3000, north: north, speed: 12, heading: 0),
        );
        expect(result.decision, ApproachDecision.keep, reason: '$second s');
      }
      for (var east = -3000.0; east <= -690; east += 30, second++) {
        final result = gate.add(at(second, east));
        if (result.decision == ApproachDecision.start) return;
        expect(result.decision, ApproachDecision.keep);
      }
      fail('never started');
    },
  );

  test('a crawling jam before the portal keeps waiting', () {
    final gate = ApproachGate([target]);
    for (var second = 0; second < 900; second++) {
      final result = gate.add(at(second, -3000.0 + second, speed: 1));
      expect(result.decision, ApproachDecision.keep, reason: '$second s');
    }
  });

  test('parked for 300 s within 4 km abandons', () {
    final gate = ApproachGate([target]);
    for (var second = 0; second < 300; second++) {
      final jitter = second.isEven ? 6.0 : -6.0;
      final result = gate.add(at(second, -3000 + jitter, speed: 0));
      expect(result.decision, ApproachDecision.keep, reason: '$second s');
    }
    final result = gate.add(at(300, -3000, speed: 0));
    expect(result.decision, ApproachDecision.abandon);
    expect(result.reason, 'stopped');
  });

  test('a moving spell resets the parked clock', () {
    final gate = ApproachGate([target]);
    for (var second = 0; second < 250; second++) {
      gate.add(at(second, -3000, speed: 0));
    }
    gate.add(at(250, -3000, speed: 12));
    for (var second = 251; second < 500; second++) {
      expect(
        gate.add(at(second, -3000, speed: 0)).decision,
        ApproachDecision.keep,
        reason: '$second s',
      );
    }
  });

  test('abandons on the first trusted fix 20 km away', () {
    final result = ApproachGate([target]).add(at(0, -20000));
    expect(result.decision, ApproachDecision.abandon);
    expect(result.reason, 'far');
  });

  test('abandons after 120 s of driving away outside 4 km', () {
    final gate = ApproachGate([target]);
    for (var second = 0; second < 120; second++) {
      final result = gate.add(at(second, -6000.0 - 20 * second, heading: 270));
      expect(result.decision, ApproachDecision.keep, reason: '$second s');
    }
    final result = gate.add(at(120, -8400, heading: 270));
    expect(result.decision, ApproachDecision.abandon);
    expect(result.reason, 'away');
  });

  test('an inaccurate fix neither starts nor abandons', () {
    final gate = ApproachGate([target]);
    expect(gate.add(at(0, -300, accuracy: 80)).decision, ApproachDecision.keep);
    expect(
      gate.add(at(1, -20000, accuracy: 80)).decision,
      ApproachDecision.keep,
    );
  });

  test('every catalog approach start before the target', () {
    final sections = SectionCatalog.parse(
      File('assets/data/catalog.json').readAsStringSync(),
    );
    final targets = [for (final s in sections) ?s.approach];
    expect(targets, hasLength(5));
    for (final approach in targets) {
      final gate = ApproachGate(targets);
      final heading = approach.headingDeg * pi / 180;
      final perDegreeEast = cos(approach.entry.latitude * pi / 180);
      ApproachResult? started;
      for (var back = 2000.0; back > 0 && started == null; back -= 30) {
        final second = ((2000 - back) / 30).round();
        final result = gate.add(
          PositionFix(
            latitude:
                approach.entry.latitude - back * cos(heading) * degreesPerMeter,
            longitude:
                approach.entry.longitude -
                back * sin(heading) * degreesPerMeter / perDegreeEast,
            speedMps: 30,
            headingDeg: approach.headingDeg,
            accuracyMeters: 5,
            timestampMs: 1000000 + second * 1000,
            receivedMs: 1000000 + second * 1000,
            monotonicMs: second * 1000,
          ),
        );
        if (result.decision == ApproachDecision.start) started = result;
      }
      expect(started?.sectionId, approach.sectionId);
    }
  });

  group('the end of an automatic drive', () {
    // A short section on the equator, crossed eastward from 0 to 100 m.
    RoadSection section({bool measured = true}) => RoadSection(
      id: 'short',
      polyline: const [
        GeoPoint(0, -200 * degreesPerMeter),
        GeoPoint(0, 3000 * degreesPerMeter),
      ],
      entry: const Gate(
        GeoPoint(-10 * degreesPerMeter, 0),
        GeoPoint(10 * degreesPerMeter, 0),
      ),
      exit: const Gate(
        GeoPoint(-10 * degreesPerMeter, 100 * degreesPerMeter),
        GeoPoint(10 * degreesPerMeter, 100 * degreesPerMeter),
      ),
      lengthMeters: 100,
      measurementEnabled: measured,
    );

    test('comes 15 s after the section is completed', () {
      final end = AutoDriveEnd(section: section());
      expect(end.add(at(0, 0), SectionPhase.measuring), isNull);
      expect(end.add(at(1, 100), SectionPhase.completed), isNull);
      expect(end.add(at(15, 500), SectionPhase.idle), isNull);
      expect(end.add(at(16, 530), SectionPhase.idle), 'completed');
    });

    test('comes after 300 s with no section in sight', () {
      final end = AutoDriveEnd();
      expect(end.add(at(0, 0), SectionPhase.approaching), isNull);
      expect(end.add(at(299, 0), SectionPhase.idle), isNull);
      expect(end.add(at(300, 0), SectionPhase.missedEntry), 'idle');
    });

    test('never comes from unreliable GPS inside a tunnel', () {
      final end = AutoDriveEnd(section: section());
      expect(end.add(at(0, 0), SectionPhase.measuring), isNull);
      expect(end.add(at(900, 50), SectionPhase.degraded), isNull);
      expect(end.add(at(901, 60), SectionPhase.measuring), isNull);
    });

    test('comes 300 m past an exit that was not measured', () {
      final end = AutoDriveEnd(section: section());
      expect(end.add(at(0, 50), SectionPhase.measuring), isNull);
      expect(end.add(at(5, 110), SectionPhase.degraded), isNull);
      expect(end.add(at(15, 390), SectionPhase.idle), isNull);
      expect(end.add(at(16, 420), SectionPhase.idle), 'passed');
    });

    test('comes after 30 min without a single usable fix', () {
      final end = AutoDriveEnd(section: section());
      expect(end.add(at(0, 0), SectionPhase.measuring), isNull);
      expect(end.add(at(1799, 50), SectionPhase.degraded), isNull);
      expect(end.add(at(1800, 50), SectionPhase.degraded), 'lost');
    });

    test('of an unmeasured section comes 1 km past its exit', () {
      final end = AutoDriveEnd(section: section(measured: false));
      expect(end.add(at(0, -200), SectionPhase.idle), isNull);
      expect(end.add(at(1, 100), SectionPhase.idle), isNull);
      expect(end.add(at(2, 1090), SectionPhase.idle), isNull);
      expect(end.add(at(3, 1120), SectionPhase.idle), 'passed');
    });

    test('of an unmeasured section comes after 15 min without its exit', () {
      final end = AutoDriveEnd(section: section(measured: false));
      expect(end.add(at(0, -2000), SectionPhase.idle), isNull);
      expect(end.add(at(899, -2000), SectionPhase.idle), isNull);
      expect(end.add(at(900, -2000), SectionPhase.idle), 'timeout');
    });
  });

  test('gives up after three minutes without a usable fix', () {
    final gate = ApproachGate([target]);
    for (var second = 0; second < 180; second++) {
      final result = gate.add(at(second, -3000, speed: 0, accuracy: 65));
      expect(result.decision, ApproachDecision.keep, reason: '$second s');
    }
    final result = gate.add(at(180, -3000, speed: 0, accuracy: 65));
    expect(result.decision, ApproachDecision.abandon);
    expect(result.reason, 'noFix');
  });

  test('one usable fix restarts the wait for a signal', () {
    final gate = ApproachGate([target]);
    gate.add(at(0, -3000, accuracy: 65));
    gate.add(at(170, -2900));
    expect(
      gate.add(at(200, -2800, accuracy: 65)).decision,
      ApproachDecision.keep,
    );
    expect(
      gate.add(at(381, -2700, accuracy: 65)).decision,
      ApproachDecision.abandon,
    );
  });
}
