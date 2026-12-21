import 'dart:async';

import '../../core/utils/geo_math.dart';
import '../models/highway_section.dart';
import '../models/telemetry_fix.dart';

/// Debug-only GPS simulator streaming realistic highway coordinates along
/// a Slovenian section (e.g. A1 Trojane – Blagovica), supporting live speed
/// changes (60–180 km/h) and a 10-second tunnel GPS dropout.
class MockGpsService {
  StreamController<TelemetryFix>? _controller;
  Timer? _timer;
  bool _running = false;
  double _speedKmh = 112.0;
  double _distanceMeters = -250.0; // Start slightly before entry portal
  int _tunnelDropoutRemainingTicks = 0;

  bool get isRunning => _running;
  double get speedKmh => _speedKmh;
  bool get isTunnelDropoutActive => _tunnelDropoutRemainingTicks > 0;
  int get tunnelDropoutSecondsRemaining => _tunnelDropoutRemainingTicks;

  void setSpeedKmh(double speedKmh) {
    _speedKmh = speedKmh.clamp(60.0, 180.0);
  }

  /// Simulates losing GPS lock inside a Slovenian highway tunnel for [seconds].
  void triggerTunnelDropout({int seconds = 10}) {
    if (!_running) return;
    _tunnelDropoutRemainingTicks = seconds;
  }

  /// Starts streaming simulated 1 Hz telemetry fixes along [section].
  Stream<TelemetryFix> startSectionDrive(
    HighwaySection section, {
    double initialSpeedKmh = 112.0,
    double startOffsetMeters = -40.0,
  }) {
    stop();
    _speedKmh = initialSpeedKmh.clamp(60.0, 180.0);
    _distanceMeters = startOffsetMeters;
    _tunnelDropoutRemainingTicks = 0;
    _running = true;

    final controller = StreamController<TelemetryFix>.broadcast();
    _controller = controller;
    final poly = section.effectivePolyline;
    final totalMeters = section.lengthMeters.toDouble();

    void emitTick() {
      if (!_running || controller.isClosed) return;

      final speedMps = _speedKmh / 3.6;
      _distanceMeters += speedMps;

      if (_tunnelDropoutRemainingTicks > 0) {
        // Vehicle keeps moving through the tunnel while GPS fixes drop out.
        _tunnelDropoutRemainingTicks--;
        return;
      }

      if (_distanceMeters <= 0) {
        // Approaching entry portal from behind along the entry heading.
        final pose = GeoMath.interpolatePolyline(poly, 0.0);
        controller.add(
          TelemetryFix(
            latitude: pose.lat,
            longitude: pose.lng,
            speedMps: speedMps,
            headingDeg: section.entryHeadingDeg,
            accuracyMeters: 4.0,
            timestamp: DateTime.now(),
            isSimulated: true,
          ),
        );
        return;
      }

      final fraction = (_distanceMeters / totalMeters).clamp(0.0, 1.0);
      final pose = GeoMath.interpolatePolyline(poly, fraction);
      controller.add(
        TelemetryFix(
          latitude: pose.lat,
          longitude: pose.lng,
          speedMps: speedMps,
          headingDeg:
              fraction < 0.05 ? section.entryHeadingDeg : pose.headingDeg,
          accuracyMeters: 4.5,
          timestamp: DateTime.now(),
          isSimulated: true,
        ),
      );

      if (_distanceMeters >= totalMeters + 120.0) {
        stop();
      }
    }

    // Emit initial fix immediately so entry triggers right away.
    Future<void>.microtask(emitTick);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => emitTick());

    return controller.stream;
  }

  void stop() {
    _running = false;
    _tunnelDropoutRemainingTicks = 0;
    _timer?.cancel();
    _timer = null;
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null && !ctrl.isClosed) {
      unawaited(ctrl.close());
    }
  }
}
