import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'car_snapshot.dart';
import 'session.dart';

/// One-way feed to the car displays. It only listens: nothing a display does,
/// fails to do or throws can reach the drive.
final class CarPort {
  CarPort(this._source, this._read) {
    _source.addListener(_changed);
  }

  factory CarPort.session(Session session) => CarPort(
    session,
    () => session.running && !session.demo
        ? CarSnapshot.from(
            session.reading,
            tripAverageKmh: session.tripAverageKmh,
            currentKmh: session.displayCurrentKmh,
            sl: session.sl,
            alerts: session.alerts,
          )
        : null,
  );

  static const _channel = MethodChannel('si.sekcijsko.app/car_bridge');
  static const _interval = Duration(seconds: 1);

  /// Displays treat a view older than 15 seconds as dead.
  static const _heartbeat = Duration(seconds: 5);

  final Listenable _source;

  /// The view of the current drive, or null without one.
  final CarSnapshot? Function() _read;
  Timer? _cooldown, _alive;
  CarSnapshot? _sent;

  /// The engine reports a finished section for a single fix.
  CarSnapshot? _result;
  bool _driving = false, _missing = false, _closed = false;

  void _changed() {
    final live = _read();
    if (live == null) return _end();
    _driving = true;
    final view = _held(live);
    if (view == _sent) return;
    if (view.phase == _sent?.phase && (_cooldown?.isActive ?? false)) return;
    _update(view);
  }

  CarSnapshot _held(CarSnapshot live) {
    switch (live.phase) {
      case CarPhase.completed:
        return _result = live;
      case CarPhase.waiting || CarPhase.noSignal:
        return _result?.withCurrent(live.currentKmh) ?? live;
      case CarPhase.approaching || CarPhase.measuring || CarPhase.over:
        _result = null;
        return live;
    }
  }

  void _update(CarSnapshot view) {
    _sent = view;
    _cooldown?.cancel();
    _cooldown = Timer(_interval, _changed);
    _alive?.cancel();
    _alive = Timer(_heartbeat, () {
      _sent = null;
      _changed();
    });
    unawaited(_send('update', view.toMap()));
  }

  void _end() {
    if (!_driving) return;
    _cooldown?.cancel();
    _alive?.cancel();
    final result = _result;
    _driving = false;
    _sent = null;
    _result = null;
    unawaited(_send('end', result?.toMap()));
    _missing = false;
  }

  Future<void> _send(String method, Map<String, Object?>? view) async {
    if (_missing) return;
    try {
      await _channel.invokeMethod<void>(method, view);
    } on MissingPluginException {
      // This build has no car display. Ask again with the next drive.
      if (_driving) _missing = true;
      debugPrint('Tempo car: no display');
    } catch (e) {
      debugPrint('Tempo car: $method ${e.runtimeType}');
    }
  }

  void dispose() {
    if (_closed) return;
    _closed = true;
    _source.removeListener(_changed);
    _end();
  }
}
