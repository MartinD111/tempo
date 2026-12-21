import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/section_engine.dart';
import 'tracking_port.dart';

const internal = kDebugMode;

enum Issue {
  denied,
  serviceDisabled,
  approximate,
  restricted,
  stopped,
  unavailable,
  background,
  alerts,
  demo,
}

class Session extends ChangeNotifier {
  Session(this.port);
  final TrackingPort port;
  Access access = Access({});
  Issue? issue;
  bool busy = false, demo = false, ended = false, alerts = false, sl = true;
  bool get running => access.running;
  bool get active => demo || running || access.validating;
  bool _closed = false;
  bool visible = true, hidden = false;
  DemoRoute? _probe;
  DateTime? _deadline;
  bool get armed => _probe != null;
  Future<DemoRoute> _route() async => DemoRoute.parse(
    await rootBundle.loadString('assets/demo/route.json'),
    await rootBundle.loadString('assets/demo/drive.gpx'),
  );
  Future<void> armProbe() => _run(() async {
    if (!internal || !running || hidden || !access.notifications || !alerts) {
      return;
    }
    if (armed) {
      _probe = null;
      return;
    }
    final id = _id;
    final route = await _route();
    if (_closed || id != _id || !running) return;
    _probe = route;
    _deadline = DateTime.now().add(const Duration(minutes: 1));
    _record('synthetic warning armed for 60s');
  });
  void _backgroundProbe(int age) {
    final route = _probe;
    if (route == null || !running) return;
    if (DateTime.now().isAfter(_deadline!)) {
      _probe = null;
      _record('probe expired');
      return;
    }
    if (!hidden || age > 2000 || !alerts || !access.notifications) return;
    _probe = null;
    final engine = SectionEngine(route.sections);
    if (route.fixes.map(engine.add).any((r) => r.alert == 'warning')) {
      _record('synthetic warning in background, fresh fix age=${age}ms');
      unawaited(
        _alert(
          'warning',
          sl
              ? 'DEMO · Preizkus opozorila v ozadju.'
              : 'DEMO · Background warning test.',
        ),
      );
    }
  }

  int _last = 0;
  String _id = '';
  final log = ListQueue<String>();
  StreamSubscription<TrackingEvent>? _sub;
  Timer? _timer;
  SectionEngine _engine = SectionEngine(const []);
  SectionReading reading = const SectionReading(SectionPhase.idle);

  void _changed() {
    if (!_closed) notifyListeners();
  }

  void _record(String entry) {
    if (!internal || _closed) return;
    if (log.length >= 200) log.removeFirst();
    log.add('${DateTime.now().toIso8601String().substring(11, 23)} $entry');
  }

  void clear() {
    log.clear();
    _changed();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_closed || busy) return;
    busy = true;
    issue = null;
    _changed();
    try {
      await task();
    } catch (e) {
      _record('failure ${e.runtimeType}');
      issue = Issue.unavailable;
      if (demo) {
        _reset();
        issue = Issue.demo;
      }
    } finally {
      busy = false;
      _changed();
    }
  }

  Future<void> init() async {
    _sub = port.events.listen(
      _event,
      onError: (Object error) {
        _record('stream ${error.runtimeType}');
        if (!demo) {
          issue = Issue.unavailable;
          reading = const SectionReading(SectionPhase.degraded);
          _changed();
        }
      },
    );
    await refresh();
  }

  Future<void> refresh() => _run(() async {
    if (demo) return;
    final wasRunning = running;
    await _sync();
    if (wasRunning && !running) {
      issue = access.precise ? Issue.stopped : _permissionIssue;
    }
  });

  Issue get _permissionIssue => switch (access.permission) {
    'approximate' => Issue.approximate,
    'restricted' => Issue.restricted,
    'serviceDisabled' => Issue.serviceDisabled,
    _ => Issue.denied,
  };
  Future<void> _sync() async {
    access = await port.snapshot();
    if (_closed) return;
    if (access.optedIn &&
        (!access.precise || !access.background || !internal)) {
      await port.setAutomaticMonitoring(false);
      access = await port.snapshot();
    }
    if (access.running && !access.precise) {
      await port.stopManualDrive();
      access = await port.snapshot();
    }
    _record(
      'permission=${access.permission} manual=$running auto=${access.automatic} validating=${access.validating} alerts=${access.notifications}',
    );
    if (!running && !access.validating) {
      _reset();
      return;
    }
    if (access.sessionId != _id) {
      _reset();
      _id = access.sessionId;
      _watch();
    }
    for (final e in await port.recover(_last)) {
      _event(e, replayed: true);
    }
  }

  void _reset() {
    _timer?.cancel();
    _probe = null;
    _last = 0;
    _id = '';
    demo = false;
    ended = false;
    // Intentionally empty until a catalog passes provenance and route review.
    _engine = SectionEngine(const []);
    reading = const SectionReading(SectionPhase.idle);
  }

  Future<bool> _precise() async {
    access = await port.snapshot();
    if (access.permission == 'denied') {
      await port.request('requestPermission');
      access = await port.snapshot();
    }
    if (!access.precise) issue = _permissionIssue;
    return access.precise && !_closed;
  }

  Future<void> manual() => _run(() async {
    if (active || !await _precise()) return;
    if (!await port.startManualDrive()) {
      issue = Issue.unavailable;
      return;
    }
    if (_closed) {
      await port.stopManualDrive();
      return;
    }
    try {
      await _sync();
      if (!running) issue = Issue.unavailable;
    } catch (_) {
      access = Access({...access.values, 'running': true});
      if (await port.stopManualDrive()) {
        _reset();
        access = Access({...access.values, 'running': false});
      }
      rethrow;
    }
  });
  Future<void> automatic(bool enabled) => _run(() async {
    if (enabled) {
      if (!internal || active || !access.supported || !await _precise()) return;
      if (!access.background) {
        await port.request('requestBackground');
        access = await port.snapshot();
        if (!access.background) {
          issue = Issue.background;
          return;
        }
      }
      if (defaultTargetPlatform == TargetPlatform.android && !access.motion) {
        await port.request('requestMotion');
      }
    }
    final ok = await port.setAutomaticMonitoring(enabled);
    await _sync();
    if (!ok || access.optedIn != enabled) issue = Issue.unavailable;
  });
  Future<void> stop() => _run(() async {
    if (demo) {
      _reset();
      return;
    }
    if (access.validating) await port.setAutomaticMonitoring(false);
    if (running) await port.stopManualDrive();
    await _sync();
    if (active) issue = Issue.unavailable;
  });
  Future<void> openSettings() => _run(() => port.request('openAppSettings'));
  Future<void> enableAlerts(bool enable) => _run(() async {
    if (active) return;
    if (enable && !access.notifications) {
      await port.request('requestNotifications');
      await _sync();
    }
    alerts = enable && access.notifications;
    if (enable && !alerts) issue = Issue.alerts;
  });
  Future<bool> _alert(String kind, String text) async {
    try {
      final ok = await port.alert(kind, text);
      _record('alert $kind accepted=$ok');
      return ok;
    } catch (e) {
      _record('alert $kind ${e.runtimeType}');
      return false;
    }
  }

  Future<void> testAlert(bool speech) => _run(() async {
    if (active) return;
    final text = sl ? 'Preizkus opozorila Tempo.' : 'Tempo alert test.';
    final elapsed = Stopwatch()..start();
    if (speech && await _alert('speech', text)) return;
    if (!visible || elapsed.elapsedMilliseconds > 2000) return;
    if (!_closed &&
        !active &&
        (!access.notifications || !await _alert('test', text))) {
      issue = Issue.alerts;
    }
  });
  void _watch() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 4), () {
      reading = const SectionReading(SectionPhase.degraded, reason: 'timeout');
      _record('timeout');
      _changed();
      unawaited(refresh());
    });
  }

  void _event(TrackingEvent e, {bool replayed = false}) {
    if (_closed || demo) return;
    if (e.session != _id) {
      if (!busy && !replayed) unawaited(refresh());
      return;
    }
    if (e.sequence <= _last) return;
    if (e.sequence != _last + 1) {
      _record('event gap');
      _engine = SectionEngine(const []);
    }
    _last = e.sequence;
    final fix = e.fix;
    if (fix == null) {
      _reset();
      access = Access({
        ...access.values,
        'running': false,
        'validating': false,
      });
      _changed();
      if (!busy) unawaited(refresh());
      return;
    }
    final age = DateTime.now().millisecondsSinceEpoch - fix.timestampMs;
    _record(
      'fix #$_last age=${age}ms ±${fix.accuracyMeters.round()}m replay=$replayed',
    );
    if (age < 0 || age > 3000) {
      reading = const SectionReading(SectionPhase.degraded, reason: 'late');
      _changed();
      return;
    }
    _watch();
    _process(fix, canNotify: !replayed);
    if (internal && !replayed) _backgroundProbe(age);
  }

  void _process(PositionFix fix, {required bool canNotify}) {
    reading = _engine.add(fix);
    _record(
      '${demo ? "demo" : "live"} ${reading.phase.name} ${reading.reason}',
    );
    final kind = reading.alert;
    if (kind != null && canNotify && alerts && access.notifications) {
      final text = switch (kind) {
        'enter' => sl ? 'Začetek odseka.' : 'Section started.',
        'exit' => sl ? 'Konec odseka.' : 'Section ended.',
        _ =>
          sl
              ? 'Upoštevaj omejitev. Hitrost zmanjšaj postopoma, ko je varno.'
              : 'Observe the limit. Slow down gradually when safe.',
      };
      unawaited(_alert(kind, text));
    }
    _changed();
  }

  Future<void> startDemo() => _run(() async {
    if (active || access.optedIn) return;
    _reset();
    demo = true;
    _changed();
    final route = await _route();
    if (_closed || !demo) return;
    _engine = SectionEngine(route.sections);
    var index = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 160), (t) {
      _process(route.fixes[index++], canNotify: false);
      if (index == route.fixes.length ||
          reading.phase == SectionPhase.completed) {
        ended = true;
        t.cancel();
        _changed();
      }
    });
  });
  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    unawaited(_sub?.cancel());
    super.dispose();
  }
}
