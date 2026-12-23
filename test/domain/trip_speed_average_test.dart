import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/domain/section_engine.dart';

void main() {
  final trip = TripSpeedAverage();
  setUp(trip.reset);

  void sample(
    int time,
    double speed, {
    double accuracy = 4,
    int receiptDelay = 0,
    int? sensorTime,
  }) {
    trip.add(
      PositionFix(
        latitude: 46,
        longitude: 14,
        speedMps: speed,
        headingDeg: 90,
        accuracyMeters: accuracy,
        timestampMs: time,
        receivedMs: time + receiptDelay,
        monotonicMs: sensorTime ?? time,
      ),
      nowMs: 20000,
    );
  }

  test('weights irregular intervals and includes time spent stationary', () {
    sample(0, 20);
    expect(trip.kmh, isNull);
    sample(1000, 0, accuracy: 18);
    expect(trip.kmh, 36);
    sample(4000, 0);
    expect(trip.kmh, 9);
    sample(4000, 50);
    sample(5000, 0);
    expect(trip.kmh, closeTo(7.2, 0.001));
  });

  test('does not integrate across a bad sample, clock change, or a gap', () {
    sample(0, 20);
    sample(1000, 20);
    sample(2000, 30, accuracy: -1);
    sample(3000, 40);
    sample(4000, 40, sensorTime: 7000);
    sample(9000, 50, sensorTime: 12000);
    sample(10000, 50, receiptDelay: 3500);
    sample(11000, 10);
    expect(trip.kmh, 72);
    sample(12000, 10);
    expect(trip.kmh, 54);
    trip.reset();
    expect(trip.kmh, isNull);
  });

  test('an out-of-order sample cannot double-count an elapsed interval', () {
    sample(0, 20);
    sample(1000, 20);
    trip.breakContinuity();
    sample(500, 0);
    sample(1500, 0);
    expect(trip.kmh, 72);
    sample(2500, 0);
    expect(trip.kmh, 36);
  });
}
