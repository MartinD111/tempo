import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/section_engine.dart';

typedef Payload = Map<Object?, Object?>;

final class Access {
  Access(Payload data) : values = Map.unmodifiable(data);
  final Payload values;
  String get permission => values['permission'] as String? ?? 'denied';
  bool get precise => permission == 'granted';
  bool get running => values['running'] == true;
  bool get validating => values['validating'] == true;

  /// `idle`, `validating`, `manual` or `automatic`.
  String get mode =>
      values['mode'] as String? ??
      (running
          ? 'manual'
          : validating
          ? 'validating'
          : 'idle');
  bool get supported => values['supported'] == true;
  bool get background => values['background'] == true;
  bool get automatic =>
      precise && background && supported && values['automatic'] == true;
  bool get optedIn => values['optedIn'] == true || values['automatic'] == true;
  bool get notifications => values['notifications'] == true;
  bool get motion => values['motion'] == true;
  String get sessionId => values['sessionId'] as String? ?? '';
}

final class TrackingEvent {
  TrackingEvent(this.session, this.sequence, this.source, this.fix)
    : authorizationChanged = false;
  TrackingEvent._authorization()
    : session = '',
      sequence = 0,
      source = '',
      fix = null,
      authorizationChanged = true;

  final String session, source;
  final int sequence;
  final PositionFix? fix;
  final bool authorizationChanged;

  factory TrackingEvent.decode(Payload m) {
    if (m['version'] == 1 && m['kind'] == 'authorizationChanged') {
      return TrackingEvent._authorization();
    }
    double number(String key) {
      final n = m[key];
      if (n is! num || !n.isFinite) {
        throw const FormatException('invalid measurement');
      }
      return n.toDouble();
    }

    if (m['version'] != 1 ||
        m['sessionId'] is! String ||
        m['sessionId'] == '' ||
        m['sequence'] is! int ||
        m['source'] is! String) {
      throw const FormatException('invalid envelope');
    }
    return TrackingEvent(
      m['sessionId']! as String,
      m['sequence']! as int,
      m['source']! as String,
      m['kind'] == 'stopped'
          ? null
          : PositionFix(
              latitude: number('latitude'),
              longitude: number('longitude'),
              timestampMs: number('timestampMs').toInt(),
              receivedMs: number('receivedMs').toInt(),
              monotonicMs: (m['monotonicMs'] as num?)?.toInt(),
              speedMps: number('speedMps'),
              headingDeg: number('headingDeg'),
              accuracyMeters: number('accuracyMeters'),
            ),
    );
  }
}

abstract interface class TrackingPort {
  Future<Access> snapshot();
  Future<bool> startManualDrive();
  Future<bool> stopManualDrive();
  Future<bool> setAutomaticMonitoring(bool enable);

  /// Turns a waiting wake into a drive, keeping its session.
  Future<bool> promoteAutomatic(String title);

  /// Ends a waiting wake or an automatic drive. Opt-in stays.
  Future<bool> endAutomatic(String reason);
  Future<Object?> request(String method);
  Future<bool> alert(String kind, String text);
  Stream<TrackingEvent> get events;
  Future<List<TrackingEvent>> recover(int after);
}

base class DevicePort implements TrackingPort {
  static const _methods = MethodChannel('si.sekcijsko.app/native_engine');
  static const _stream = EventChannel('si.sekcijsko.app/location_stream');
  @override
  Future<Access> snapshot() async {
    final response = _methods.invokeMapMethod<Object?, Object?>('snapshot');
    final state = defaultTargetPlatform == TargetPlatform.iOS
        ? await response.timeout(const Duration(seconds: 5))
        : await response;
    return Access(state ?? {});
  }

  Future<bool> _call(String method, [Object? args]) async =>
      await _methods.invokeMethod<bool>(method, args) ?? false;
  @override
  Future<bool> startManualDrive() => _call('startManualDrive');
  @override
  Future<bool> stopManualDrive() => _call('stopManualDrive');
  @override
  Future<bool> setAutomaticMonitoring(bool enable) =>
      _call('setAutomaticMonitoring', enable);
  @override
  Future<bool> promoteAutomatic(String title) =>
      _call('promoteAutomatic', title);
  @override
  Future<bool> endAutomatic(String reason) => _call('endAutomatic', reason);
  @override
  Future<Object?> request(String method) =>
      _methods.invokeMethod<Object?>(method);

  @override
  Future<bool> alert(String kind, String text) => kind == 'speech'
      ? _call('testSpeech', text)
      : _call('notify', {'kind': kind, 'text': text});
  @override
  Stream<TrackingEvent> get events => _stream.receiveBroadcastStream().map(
    (dynamic raw) => TrackingEvent.decode(raw as Payload),
  );
  @override
  Future<List<TrackingEvent>> recover(int after) async {
    final entries = await _methods.invokeListMethod<Object?>('recover', after);
    return [
      for (final m in entries ?? const []) TrackingEvent.decode(m as Payload),
    ];
  }
}
