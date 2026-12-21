import 'package:flutter/foundation.dart';

/// Connectivity/lock state of the GPS telemetry pipeline.
enum GpsSignalState {
  locked,
  searching,
  tunnel,
  disabled,
  simulated,
}

/// Normalized GPS telemetry reading from either hardware [Geolocator] or debug simulation.
@immutable
class TelemetryFix {
  const TelemetryFix({
    required this.latitude,
    required this.longitude,
    required this.speedMps,
    required this.headingDeg,
    required this.accuracyMeters,
    required this.timestamp,
    this.isSimulated = false,
  });

  final double latitude;
  final double longitude;

  /// Instantaneous speed in m/s (`>= 0`).
  final double speedMps;

  /// Course over ground in degrees `[0, 360)`.
  final double headingDeg;

  /// Horizontal accuracy radius in meters.
  final double accuracyMeters;

  final DateTime timestamp;
  final bool isSimulated;

  double get speedKmh => (speedMps < 0 ? 0.0 : speedMps) * 3.6;
}
