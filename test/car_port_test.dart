import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/main.dart';
import 'package:sekcijsko_merjenje/tracking/car_port.dart';
import 'package:sekcijsko_merjenje/tracking/car_snapshot.dart';
import 'package:sekcijsko_merjenje/tracking/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_tracking_port.dart';

const _channel = MethodChannel('si.sekcijsko.app/car_bridge');

CarSnapshot _at(
  int? average, {
  CarPhase phase = CarPhase.measuring,
  int? current = 90,
}) => CarSnapshot(
  phase: phase,
  status: phase.name,
  language: 'sl',
  averageKmh: average,
  currentKmh: current,
);

/// A drive under the test's control. Null means no drive.
class _Drive extends ValueNotifier<CarSnapshot?> {
  _Drive() : super(null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  Future<Object?> Function(MethodCall)? native;

  setUp(() {
    calls = [];
    native = null;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return native?.call(call);
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  List<String> methods() => [for (final c in calls) c.method];
  Object? value(String key) => (calls.last.arguments as Map?)?[key];

  (_Drive, CarPort) start() {
    final drive = _Drive();
    final port = CarPort(drive, () => drive.value);
    addTearDown(drive.dispose);
    addTearDown(port.dispose);
    return (drive, port);
  }

  group('sending', () {
    testWidgets('nothing is sent without a drive', (tester) async {
      final (drive, _) = start();
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      drive.notifyListeners();
      await tester.pump(const Duration(seconds: 20));
      expect(calls, isEmpty);
    });

    testWidgets('changes go out once a second, ending on the latest', (
      tester,
    ) async {
      final (drive, port) = start();
      for (final average in [90, 91, 92]) {
        drive.value = _at(average);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(calls, hasLength(1));
      expect(value('averageKmh'), 90);
      await tester.pump(const Duration(seconds: 1));
      expect(calls, hasLength(2));
      expect(value('averageKmh'), 92);
      port.dispose();
    });

    testWidgets('a phase change goes out at once', (tester) async {
      final (drive, port) = start();
      drive.value = _at(100);
      await tester.pump(const Duration(milliseconds: 10));
      drive.value = _at(101, phase: CarPhase.over);
      await tester.pump(const Duration(milliseconds: 10));
      expect(calls, hasLength(2));
      expect(value('phase'), 'over');
      port.dispose();
    });

    testWidgets('an unchanged view is only repeated to prove it is alive', (
      tester,
    ) async {
      final (drive, port) = start();
      drive.value = _at(90);
      await tester.pump();
      drive.value = _at(90, current: 90);
      await tester.pump(const Duration(seconds: 4));
      expect(calls, hasLength(1));
      await tester.pump(const Duration(seconds: 2));
      expect(calls, hasLength(2));
      port.dispose();
    });

    testWidgets('a finished section stays until the next one and the end', (
      tester,
    ) async {
      final (drive, _) = start();
      drive.value = _at(97, phase: CarPhase.completed);
      await tester.pump();
      drive.value = _at(60, phase: CarPhase.waiting, current: 40);
      await tester.pump(const Duration(seconds: 1));
      expect(value('phase'), 'completed');
      expect(value('averageKmh'), 97);
      expect(value('currentKmh'), 40);
      drive.value = _at(60, phase: CarPhase.approaching);
      await tester.pump();
      expect(value('phase'), 'approaching');
      drive.value = _at(95, phase: CarPhase.completed);
      await tester.pump();
      drive.value = null;
      await tester.pump();
      expect(calls.last.method, 'end');
      expect(value('averageKmh'), 95);
    });

    testWidgets('a drive without a finished section ends without a result', (
      tester,
    ) async {
      final (drive, _) = start();
      drive.value = _at(90);
      await tester.pump(const Duration(milliseconds: 1500));
      drive.value = null;
      await tester.pump();
      expect(calls.last.method, 'end');
      expect(calls.last.arguments, isNull);
      final sent = calls.length;
      await tester.pump(const Duration(seconds: 20));
      expect(calls, hasLength(sent));
    });

    testWidgets('dispose during a drive ends the display once', (tester) async {
      final (drive, port) = start();
      drive.value = _at(90);
      await tester.pump();
      port.dispose();
      port.dispose();
      await tester.pump(const Duration(seconds: 20));
      expect(methods(), ['update', 'end']);
    });
  });

  group('a broken car display', () {
    testWidgets('that is missing is left alone until the next drive', (
      tester,
    ) async {
      native = (_) => throw MissingPluginException();
      final (drive, _) = start();
      drive.value = _at(90);
      await tester.pump(const Duration(seconds: 2));
      drive.value = _at(91);
      await tester.pump(const Duration(seconds: 12));
      expect(calls, hasLength(1));
      drive.value = null;
      await tester.pump();
      drive.value = _at(80);
      await tester.pump();
      expect(value('averageKmh'), 80);
      drive.value = null;
    });

    testWidgets('that throws or hangs gets the next update anyway', (
      tester,
    ) async {
      native = (_) => throw PlatformException(code: 'car');
      final (drive, _) = start();
      drive.value = _at(90);
      await tester.pump(const Duration(seconds: 1));
      native = (_) => Completer<Object?>().future;
      drive.value = _at(91);
      await tester.pump(const Duration(seconds: 1));
      drive.value = _at(92);
      await tester.pump(const Duration(seconds: 1));
      expect(calls, hasLength(3));
      expect(tester.takeException(), isNull);
      drive.value = null;
    });
  });

  group('with a real session', () {
    late FakeTrackingPort device;
    late Session session;
    late CarPort car;
    late ManualSectionReplay route;

    Future<void> begin() async {
      device = FakeTrackingPort();
      device.values.addAll({'permission': 'granted', 'notifications': true});
      session = Session(device);
      car = CarPort.session(session);
      await session.init();
      route = ManualSectionReplay();
    }

    tearDown(() async {
      car.dispose();
      session.dispose();
      await device.controller.close();
    });

    test('sends the drive and ends it when the driver stops', () async {
      await begin();
      expect(calls, isEmpty);
      await session.manual();
      device.controller.add(route.fix(1, -60, 0));
      await pumpEventQueue();
      expect(methods(), contains('update'));
      expect(value('currentKmh'), 72);
      await session.stop();
      await pumpEventQueue();
      expect(calls.last.method, 'end');
    });

    test('allows alerts only while the driver has them on', () async {
      await begin();
      await session.manual();
      await pumpEventQueue();
      expect(value('alerts'), isFalse);
      await session.stop();
      session.alerts = true;
      await session.manual();
      await pumpEventQueue();
      expect(value('alerts'), isTrue);
    });

    test('ends when the system stops the drive', () async {
      await begin();
      await session.manual();
      await pumpEventQueue();
      expect(methods(), contains('update'));
      device.values['running'] = false;
      await session.refresh();
      await pumpEventQueue();
      expect(calls.last.method, 'end');
    });

    test(
      'ends with an automatic drive, and a waiting wake shows nothing',
      () async {
        await begin();
        device.wake();
        await session.refresh();
        await pumpEventQueue();
        expect(calls, isEmpty);
        await device.promoteAutomatic('test');
        await session.refresh();
        await pumpEventQueue();
        expect(methods(), contains('update'));
        await device.endAutomatic('completed');
        await session.refresh();
        await pumpEventQueue();
        expect(calls.last.method, 'end');
      },
    );

    test('a throwing display leaves the drive running', () async {
      native = (_) => throw PlatformException(code: 'car');
      await begin();
      await session.manual();
      for (var i = 0; i < 3; i++) {
        device.controller.add(route.fix(i + 1, -60 + i * 20, i * 1000));
      }
      await pumpEventQueue();
      expect(calls, isNotEmpty);
      expect(session.running, isTrue);
      expect(session.issue, isNull);
      expect(session.reading.currentKmh, isNotNull);
      expect(device.stops, 0);
    });

    test('the demo never reaches the car', () async {
      await begin();
      await session.startDemo();
      await pumpEventQueue();
      expect(session.demo, isTrue);
      expect(calls, isEmpty);
    });
  });

  testWidgets('the app connects the drive to the car', (tester) async {
    SharedPreferences.setMockInitialValues({'pref_onboarding_done': true});
    final device = FakeTrackingPort();
    device.values.addAll({'permission': 'granted', 'running': true});
    await tester.pumpWidget(TempoApp(port: device, locale: const Locale('sl')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(methods(), contains('update'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(calls.last.method, 'end');
  });
}
