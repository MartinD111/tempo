import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/features/drive/widgets/speedometer_ring.dart';
import 'package:sekcijsko_merjenje/main.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Tempo manual drive through real Dart channel adapters', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    t.view.physicalSize = const Size(414, 650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'pref_onboarding_done': true});
    const methods = MethodChannel('si.sekcijsko.app/native_engine');
    const events = EventChannel('si.sekcijsko.app/location_stream');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var active = false;
    var permission = 'denied';
    late void Function(Object?) emit;
    final calls = <String>[];
    m.setMockMethodCallHandler(methods, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'snapshot':
          return {
            'permission': permission,
            'sessionId': 's',
            'running': active,
          };
        case 'requestPermission':
          return permission = 'granted';
        case 'startManualDrive':
          active = true;
          return true;
        case 'stopManualDrive':
          active = false;
          return true;
        case 'recover':
          return [];
        default:
          throw StateError(call.method);
      }
    });
    m.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (args, sink) {
          emit = sink.success;
        },
      ),
    );
    addTearDown(() {
      m.setMockMethodCallHandler(methods, null);
      m.setMockStreamHandler(events, null);
    });
    await t.pumpWidget(
      TempoApp(port: DevicePort(), locale: const Locale('en')),
    );
    await t.pumpAndSettle();
    final start = find.text('Start drive');
    await t.ensureVisible(start);
    await t.tap(start);
    await t.pumpAndSettle();
    expect(active, isTrue);
    final now = DateTime.now().millisecondsSinceEpoch;
    emit({
      'version': 1,
      'kind': 'fix',
      'source': 'manual',
      'sessionId': 's',
      'sequence': 1,
      'timestampMs': now,
      'receivedMs': now,
      'monotonicMs': 345,
      'speedMps': 20.0,
      'headingDeg': 91.0,
      'accuracyMeters': 7.0,
      'latitude': 0.0,
      'longitude': -150.0,
    });
    await t.pumpAndSettle();
    final ring = find.byType(SpeedometerRing);
    expect(
      find.descendant(of: ring, matching: find.text('72')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: ring, matching: find.text('CURRENT')),
      findsOneWidget,
    );
    expect(find.text('CURRENT'), findsOneWidget);
    expect(find.text('AVERAGE'), findsNothing);
    t.view.physicalSize = const Size(414, 470);
    await t.pumpAndSettle();
    final stop = find.text('Stop drive');
    final ringTop = t.getTopLeft(ring).dy;
    expect(t.getTopLeft(stop).dy, lessThan(ringTop));
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -350));
    await t.pumpAndSettle();
    expect(t.getTopLeft(ring).dy, lessThan(ringTop));
    await t.tap(stop.hitTestable());
    await t.pumpAndSettle();
    expect(active, isFalse);
    expect(find.text('Start drive'), findsOneWidget);
    expect(
      calls,
      containsAllInOrder([
        'snapshot',
        'requestPermission',
        'startManualDrive',
        'recover',
        'stopManualDrive',
      ]),
    );
    await t.ensureVisible(start);
    await t.tap(start);
    await t.pumpAndSettle();
    expect(active, isTrue);
    expect(calls.where((call) => call == 'requestPermission'), hasLength(1));
    await t.tap(stop.hitTestable());
    await t.pumpAndSettle();
    expect(active, isFalse);
    await t.pumpWidget(const SizedBox());
  });
}
