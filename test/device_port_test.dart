import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'a stalled iOS snapshot times out and can be retried',
    (tester) async {
      const methods = MethodChannel('si.sekcijsko.app/native_engine');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final stalled = Completer<Map<String, Object?>>();
      var calls = 0;
      messenger.setMockMethodCallHandler(methods, (_) async {
        if (++calls == 1) return stalled.future;
        return {'permission': 'granted'};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(methods, null));

      final port = DevicePort();
      final failed = expectLater(
        port.snapshot(),
        throwsA(isA<TimeoutException>()),
      );
      await tester.pump(const Duration(seconds: 5));
      await failed;
      expect((await port.snapshot()).precise, isTrue);
      stalled.complete({'permission': 'denied'});
      await tester.pump();
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );
  test(
    'native contract preserves units and passes explicit opt-out, recover and alerts',
    () async {
      const methods = MethodChannel('si.sekcijsko.app/native_engine');
      const events = EventChannel('si.sekcijsko.app/location_stream');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      final event = {
        'version': 1,
        'kind': 'fix',
        'source': 'manual',
        'sessionId': 's',
        'sequence': 2,
        'timestampMs': 1350,
        'receivedMs': 1380,
        'monotonicMs': 345,
        'speedMps': 20.0,
        'headingDeg': 91.0,
        'accuracyMeters': 7.0,
        'latitude': 0.0,
        'longitude': -150.0,
      };
      messenger.setMockMethodCallHandler(methods, (call) async {
        calls.add(call);
        return switch (call.method) {
          'snapshot' => {'permission': 'granted', 'notifications': true},
          'recover' => [event],
          _ => true,
        };
      });
      messenger.setMockStreamHandler(
        events,
        MockStreamHandler.inline(onListen: (args, sink) => sink.success(event)),
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(methods, null);
        messenger.setMockStreamHandler(events, null);
      });
      final port = DevicePort();
      expect((await port.snapshot()).precise, isTrue);
      await port.request('requestNotifications');
      expect(await port.startManualDrive(), isTrue);
      final sample = await port.events.first;
      expect(sample.sequence, 2);
      expect(sample.fix!.speedMps, 20);
      expect(sample.fix!.receivedMs - sample.fix!.timestampMs, 30);
      expect((await port.recover(1)).single.fix!.monotonicMs, 345);
      expect(calls.last.arguments, 1);
      expect(await port.stopManualDrive(), isTrue);
      expect(await port.setAutomaticMonitoring(false), isTrue);
      expect(calls.last.arguments, false);
      expect(await port.alert('speech', 'test'), isTrue);
      expect(calls.last.method, 'testSpeech');
      expect(await port.alert('warning', 'demo'), isTrue);
      expect(calls.last.arguments, {'kind': 'warning', 'text': 'demo'});
      expect(await port.promoteAutomatic('Logatec – Vrhnika'), isTrue);
      expect(calls.last.method, 'promoteAutomatic');
      expect(calls.last.arguments, 'Logatec – Vrhnika');
      expect(await port.endAutomatic('user'), isTrue);
      expect(calls.last.method, 'endAutomatic');
      expect(calls.last.arguments, 'user');
    },
  );
}
