import 'dart:async';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';

class FakeTrackingPort implements TrackingPort {
  final values = <String, Object?>{'supported': true, 'sessionId': 'local'};
  final requests = <String>[];
  final alerts = <String>[];
  final queue = <TrackingEvent>[];
  final controller = StreamController<TrackingEvent>.broadcast(sync: true);
  int starts = 0, stops = 0;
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
  Future<void> request(String method) async {
    requests.add(method);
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
