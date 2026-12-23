import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/domain/section_engine.dart';
import 'package:sekcijsko_merjenje/tracking/car_snapshot.dart';

SectionReading _reading(
  SectionPhase phase, {
  double? current = 98,
  double? average,
  double? limit = 100,
  double? remaining,
  String? name = 'Logatec – Vrhnika',
}) => SectionReading(
  phase,
  currentKmh: current,
  averageKmh: average,
  limitKmh: limit,
  remainingMeters: remaining,
  sectionName: name,
);

CarSnapshot _snapshot(
  SectionReading reading, {
  double? trip,
  double? current = 98,
  bool sl = true,
}) => CarSnapshot.from(
  reading,
  tripAverageKmh: trip,
  currentKmh: current,
  sl: sl,
);

void main() {
  group('phase', () {
    test('no fix yet is no signal, with nothing shown as zero', () {
      final s = _snapshot(
        const SectionReading(SectionPhase.idle),
        current: null,
      );
      expect(s.phase, CarPhase.noSignal);
      expect(s.averageKmh, isNull);
      expect(s.currentKmh, isNull);
      expect(s.limitKmh, isNull);
      expect(s.sectionName, isNull);
      expect(s.status, 'Iskanje signala GPS');
      expect(s.toMap()['averageKmh'], isNull);
      expect(s.toMap()['currentKmh'], isNull);
    });

    test('driving outside a section waits and labels the trip average', () {
      final s = _snapshot(
        const SectionReading(SectionPhase.idle, currentKmh: 82),
        current: 82,
        trip: 74.5,
      );
      expect(s.phase, CarPhase.waiting);
      expect(s.averageKmh, 74);
      expect(s.sectionAverage, isFalse);
      expect(s.currentKmh, 82);
    });

    test('approaching shows the section, its limit and the distance', () {
      final s = _snapshot(
        _reading(SectionPhase.approaching, remaining: 640),
        trip: 90,
      );
      expect(s.phase, CarPhase.approaching);
      expect(s.sectionName, 'Logatec – Vrhnika');
      expect(s.limitKmh, 100);
      expect(s.remainingMeters, 600);
      expect(s.remaining, '0,6 km');
    });

    test('measuring prefers the section average over the trip average', () {
      final s = _snapshot(
        _reading(SectionPhase.measuring, average: 97.6, remaining: 7249),
        trip: 60,
      );
      expect(s.phase, CarPhase.measuring);
      expect(s.averageKmh, 98);
      expect(s.sectionAverage, isTrue);
      expect(s.remaining, '7,2 km');
    });

    test('completed keeps the final average and marks one over the limit', () {
      final fine = _snapshot(_reading(SectionPhase.completed, average: 99));
      final over = _snapshot(_reading(SectionPhase.completed, average: 104));
      expect(fine.phase, CarPhase.completed);
      expect(fine.overLimit, isFalse);
      expect(over.phase, CarPhase.completed);
      expect(over.overLimit, isTrue);
    });

    test('lost GPS is no signal even inside a section', () {
      final s = _snapshot(
        const SectionReading(SectionPhase.degraded, reason: 'timeout'),
        current: null,
        trip: 91,
      );
      expect(s.phase, CarPhase.noSignal);
      expect(s.currentKmh, isNull);
      expect(s.sectionAverage, isFalse);
      expect(s.status, 'Nezanesljiv signal GPS');
    });

    test('a missed entry waits but still names the section', () {
      final s = _snapshot(_reading(SectionPhase.missedEntry, limit: null));
      expect(s.phase, CarPhase.waiting);
      expect(s.sectionName, 'Logatec – Vrhnika');
      expect(s.status, 'Začetka nismo zaznali');
    });
  });

  group('limit', () {
    CarPhase at(double average, {double current = 90}) => _snapshot(
      _reading(SectionPhase.measuring, average: average, current: current),
      current: current,
    ).phase;

    test('reaching it exactly, after rounding, is not over', () {
      expect(at(100), CarPhase.measuring);
      expect(at(100.5), CarPhase.measuring);
      expect(at(100.6), CarPhase.over);
    });

    test('the current speed alone counts, as on the phone', () {
      expect(at(90, current: 101), CarPhase.over);
    });

    test('a held warning stays over, as on the phone', () {
      expect(
        _snapshot(_reading(SectionPhase.warning, average: 98)).phase,
        CarPhase.over,
      );
    });
  });

  test('a real standstill is zero, not unknown', () {
    final s = _snapshot(
      _reading(SectionPhase.measuring, average: 40, current: 0),
      current: 0,
    );
    expect(s.currentKmh, 0);
  });

  test('both languages', () {
    final reading = _reading(
      SectionPhase.measuring,
      average: 90,
      remaining: 7200,
    );
    final sl = _snapshot(reading), en = _snapshot(reading, sl: false);
    expect(
      (sl.status, sl.remaining, sl.language),
      ('Merjenje poteka', '7,2 km', 'sl'),
    );
    expect(
      (en.status, en.remaining, en.language),
      ('Measuring', '7.2 km', 'en'),
    );
  });

  test('equality follows what the driver sees', () {
    CarSnapshot at(double average, double remaining) => _snapshot(
      _reading(SectionPhase.measuring, average: average, remaining: remaining),
    );
    expect(at(90.1, 7210), at(90.4, 7190));
    expect(at(90.1, 7210).hashCode, at(90.4, 7190).hashCode);
    expect(at(90.1, 7210), isNot(at(90.6, 7210)));
  });
}
