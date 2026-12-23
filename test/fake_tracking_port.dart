import 'dart:async';
import 'dart:math' as math;

import 'package:sekcijsko_merjenje/domain/section_engine.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';

class FakeTrackingPort implements TrackingPort {
  final values = <String, Object?>{'supported': true, 'sessionId': 'local'};
  final requests = <String>[];
  final alerts = <String>[];
  final queue = <TrackingEvent>[];
  final controller = StreamController<TrackingEvent>.broadcast(sync: true);
  final promoted = <String>[];
  final ended = <String>[];
  bool refusePromotion = false;
  int starts = 0, stops = 0;

  /// Native side of a wake: GPS runs, nothing is decided yet.
  void wake({String sessionId = 'local'}) => values.addAll({
    'mode': 'validating',
    'validating': true,
    'running': false,
    'optedIn': true,
    'automatic': true,
    'sessionId': sessionId,
  });

  @override
  Future<bool> promoteAutomatic(String title) async {
    if (refusePromotion) return false;
    promoted.add(title);
    values.addAll({'mode': 'automatic', 'validating': false, 'running': true});
    return true;
  }

  @override
  Future<bool> endAutomatic(String reason) async {
    ended.add(reason);
    values.addAll({'mode': 'idle', 'validating': false, 'running': false});
    return true;
  }

  @override
  Future<Access> snapshot() async => Access(values);
  @override
  Future<bool> startManualDrive() async {
    starts++;
    return values['running'] = true;
  }

  @override
  Future<bool> stopManualDrive() async {
    stops++;
    values['running'] = false;
    return true;
  }

  @override
  Future<bool> setAutomaticMonitoring(bool enable) async {
    values['automatic'] = enable;
    return true;
  }

  @override
  Future<Object?> request(String method) async {
    requests.add(method);
    return null;
  }

  @override
  Future<bool> alert(String kind, String text) async {
    alerts.add(kind);
    return true;
  }

  @override
  Stream<TrackingEvent> get events => controller.stream;
  @override
  Future<List<TrackingEvent>> recover(int after) async =>
      queue.where((e) => e.sequence > after).toList();
}

/// A straight, 100 m section for tests that exercise the native envelope.
class ManualSectionReplay {
  static GeoPoint _point(double east, double north) {
    const degreesPerMeter = 180 / (math.pi * 6371000);
    return GeoPoint(north * degreesPerMeter, east * degreesPerMeter);
  }

  ManualSectionReplay({bool measurementEnabled = true})
    : section = RoadSection(
        id: 'manual-test',
        polyline: [_point(-200, 0), _point(300, 0)],
        entry: Gate(_point(0, -10), _point(0, 10)),
        exit: Gate(_point(100, -10), _point(100, 10)),
        lengthMeters: 100,
        limitKmh: 100,
        measurementEnabled: measurementEnabled,
      );

  final RoadSection section;

  final startMs = DateTime.now().millisecondsSinceEpoch - 2900;

  TrackingEvent fix(
    int sequence,
    double east,
    int elapsedMs, {
    double north = 0,
    double speed = 20,
    double accuracy = 3,
  }) {
    final point = _point(east, north);
    return TrackingEvent.decode({
      'version': 1,
      'kind': 'fix',
      'source': 'manual',
      'sessionId': 'local',
      'sequence': sequence,
      'timestampMs': startMs + elapsedMs,
      'receivedMs': startMs + elapsedMs,
      'monotonicMs': 100000 + elapsedMs,
      'latitude': point.latitude,
      'longitude': point.longitude,
      'accuracyMeters': accuracy,
      'speedMps': speed,
      'headingDeg': 90,
    });
  }
}
