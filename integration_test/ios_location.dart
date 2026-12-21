// Isolated simulator smoke test. Never request permissions or start on hardware.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sekcijsko_merjenje/core/theme/app_theme.dart';
import 'package:sekcijsko_merjenje/features/drive/drive_screen.dart';
import 'package:sekcijsko_merjenje/tracking/session.dart';
import 'package:sekcijsko_merjenje/tracking/tracking_port.dart';

// Observe the single live stream. Recovered events cannot pass this probe.
final class _ProbePort extends DevicePort {
  final received = Completer<String>();
  final samples = <String>[];
  @override
  Stream<TrackingEvent> get events => super.events.map((event) {
    final fix = event.fix;
    if (fix != null) {
      final age = DateTime.now().millisecondsSinceEpoch - fix.timestampMs;
      final state = WidgetsBinding.instance.lifecycleState;
      final detail =
          'live #${event.sequence} age=${age}ms accuracy=${fix.accuracyMeters.round()}m phase=${state?.name}';
      samples.add(detail);
      if (!received.isCompleted &&
          state == AppLifecycleState.paused &&
          age >= 0 &&
          age < 2000 &&
          fix.accuracyMeters > 0 &&
          fix.accuracyMeters <= 12) {
        received.complete(detail);
      }
    }
    return event;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode ||
      !Platform.isIOS ||
      Platform.environment['SIMULATOR_DEVICE_NAME'] != 'Tempo External' ||
      !const bool.fromEnvironment('TEMPO_SIMULATOR_TEST')) {
    throw UnsupportedError('Dedicated iOS simulator required');
  }
  final result = File('${Directory.systemTemp.path}/tempo-smoke.txt');
  await result.writeAsString('START\n');
  final port = _ProbePort();
  final session = Session(port);
  runApp(
    MaterialApp(
      theme: buildAppTheme(isDark: true),
      home: DriveScreen(session: session, save: ({night, slovene}) async {}),
    ),
  );
  await session.init();
  await Future<void>.delayed(const Duration(seconds: 3));
  final before = await port.snapshot();
  if (!before.precise || before.running || before.optedIn) {
    await result.writeAsString(
      'FAIL precondition ${before.permission}\n',
      mode: FileMode.append,
    );
    return;
  }
  String? evidence;
  try {
    await session.manual();
    if (!session.running) throw StateError('Start rejected');
    await result.writeAsString('READY\n', mode: FileMode.append);
    evidence = await port.received.future.timeout(const Duration(seconds: 40));
  } finally {
    if (session.running) await session.stop();
    final stopped = !(await port.snapshot()).running;
    final verdict = evidence != null && stopped
        ? 'PASS $evidence'
        : 'FAIL no confirmed paused fix or stop';
    await result.writeAsString(
      '${port.samples.join("\n")}\nstopped=$stopped\n$verdict\n',
      mode: FileMode.append,
    );
  }
}
