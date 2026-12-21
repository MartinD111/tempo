import 'dart:async';

import 'package:flutter/services.dart';

import '../models/telemetry_fix.dart';

/// Permission status returned by the native iOS/Android location engine.
enum GpsPermissionOutcome {
  granted,
  serviceDisabled,
  denied,
  deniedForever,
}

/// Platform bridge talking directly to TEMPO's native GPS & Audio core:
/// - Android: `TempoLocationService` (ForegroundService `location`) + `TempoAudioAlertManager` (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`)
/// - iOS: `TempoNativeEngine` (`CLLocationManager` `.automotiveNavigation`, `pausesLocationUpdatesAutomatically = false`) + `AVAudioSession` (`.duckOthers`) + Time Sensitive alerts
///
/// Replaces `geolocator` completely to eliminate Flutter background isolate
/// and single-stream configuration pitfalls.
class NativeEngineBridge {
  static const MethodChannel _methodChannel = MethodChannel(
    'si.sekcijsko.app/native_engine',
  );
  static const EventChannel _locationChannel = EventChannel(
    'si.sekcijsko.app/location_stream',
  );

  Future<GpsPermissionOutcome> checkPermission() async {
    try {
      final raw = await _methodChannel.invokeMethod<String>('checkPermission');
      return _parseOutcome(raw);
    } on MissingPluginException {
      return GpsPermissionOutcome.denied;
    } on PlatformException {
      return GpsPermissionOutcome.denied;
    }
  }

  /// Requests "When In Use" / Fine location permission.
  /// Must ONLY be called after showing TEMPO's Prominent Disclosure screen.
  Future<GpsPermissionOutcome> requestPermission() async {
    try {
      final raw = await _methodChannel.invokeMethod<String>('requestPermission');
      return _parseOutcome(raw);
    } on MissingPluginException {
      return GpsPermissionOutcome.denied;
    } on PlatformException {
      return GpsPermissionOutcome.denied;
    }
  }

  /// Starts native Phase 1 Manual Mode background GPS tracking.
  Future<bool> startManualDrive() async {
    try {
      final ok = await _methodChannel.invokeMethod<bool>('startManualDrive');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Stops native GPS ForegroundService / CLLocationManager cleanly.
  Future<void> stopManualDrive() async {
    try {
      await _methodChannel.invokeMethod<bool>('stopManualDrive');
    } on MissingPluginException {
      // Safe no-op in tests.
    } on PlatformException {
      // Safe no-op.
    }
  }

  /// Checks whether the native engine is actively tracking (detects OS background kills).
  Future<bool> isManualDriveRunning() async {
    try {
      final running =
          await _methodChannel.invokeMethod<bool>('isManualDriveRunning');
      return running ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Plays a brief synthesized sound notification chime using transient audio
  /// ducking so Spotify dips cleanly without breaking Google Maps navigation.
  /// Supported [kind] values: `enter`, `warning`, `exit`, `test`.
  Future<bool> speakAlert(
    String text, {
    bool timeSensitive = false,
    String kind = 'enter',
  }) async {
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'speakAlert',
        <String, dynamic>{
          'text': text,
          'timeSensitive': timeSensitive,
          'kind': kind,
        },
      );
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> openAppSettings() async {
    try {
      await _methodChannel.invokeMethod<bool>('openAppSettings');
    } on MissingPluginException {
      // Safe no-op in tests.
    } on PlatformException {
      // Safe no-op.
    }
  }

  Future<void> openBatterySettings() async {
    try {
      await _methodChannel.invokeMethod<bool>('openBatterySettings');
    } on MissingPluginException {
      // Safe no-op in tests.
    } on PlatformException {
      // Safe no-op.
    }
  }

  /// Live 1 Hz stream of navigation-grade GPS fixes from Swift / Kotlin.
  Stream<TelemetryFix> locationStream() {
    return _locationChannel.receiveBroadcastStream().map((dynamic event) {
      final map = Map<String, dynamic>.from(event as Map<dynamic, dynamic>);
      final tsMs = (map['timestampMs'] as num?)?.toInt();
      return TelemetryFix(
        latitude: (map['latitude'] as num).toDouble(),
        longitude: (map['longitude'] as num).toDouble(),
        speedMps: (map['speedMps'] as num?)?.toDouble() ?? 0.0,
        headingDeg: (map['headingDeg'] as num?)?.toDouble() ?? -1.0,
        accuracyMeters: (map['accuracyMeters'] as num?)?.toDouble() ?? 10.0,
        timestamp: tsMs != null
            ? DateTime.fromMillisecondsSinceEpoch(tsMs)
            : DateTime.now(),
      );
    });
  }

  static GpsPermissionOutcome _parseOutcome(String? raw) {
    return switch (raw) {
      'granted' => GpsPermissionOutcome.granted,
      'serviceDisabled' => GpsPermissionOutcome.serviceDisabled,
      'deniedForever' => GpsPermissionOutcome.deniedForever,
      _ => GpsPermissionOutcome.denied,
    };
  }
}
