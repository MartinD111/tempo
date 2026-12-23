import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/utils/speed_smoother.dart';
import '../data/drive_history.dart';
import '../domain/section_engine.dart';
import 'tracking_port.dart';

const internal = kDebugMode;

enum Issue {
  denied,
  locationTimeout,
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
  Session(this.port, {DriveHistoryStore? history})
    : history = history ?? DriveHistoryStore();
  final TrackingPort port;
  final DriveHistoryStore history;
  List<RoadSection> catalog = const [];
  final SpeedSmoother _smoother = SpeedSmoother();
  final TripSpeedAverage _tripSpeed = TripSpeedAverage();
  double? get displayCurrentKmh => reading.currentKmh == null
      ? null
      : _smoother.current ?? reading.currentKmh;
  double? get tripAverageKmh => _tripSpeed.kmh;
  int _recordSeq = 0;
  Access access = Access({});
  Issue? issue;
  bool busy = false, demo = false, ended = false, alerts = false, sl = true;
  bool get running => access.running;
  bool get active => demo || running || access.validating;
  bool _closed = false;
  bool _refreshPending = false;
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

  Future<void> _run(
    Future<void> Function() task, {
    bool clearIssue = true,
  }) async {
    if (_closed || busy) return;
    busy = true;
    if (clearIssue) issue = null;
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
      if (_refreshPending) {
        _refreshPending = false;
        unawaited(refresh());
      }
    }
  }

  Future<void> init() async {
    try {
      final data = await rootBundle.load('assets/data/catalog.json');
      final raw = utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      catalog = SectionCatalog.parse(raw);
    } catch (e) {
      _record('catalog ${e.runtimeType}');
      catalog = const [];
    }
    _engine = SectionEngine(catalog);
    _sub = port.events.listen(
      _event,
      onError: (Object error) {
        _record('stream ${error.runtimeType}');
        if (!demo) {
          issue = Issue.unavailable;
          _engine = SectionEngine(catalog);
          _smoother.reset();
          _tripSpeed.breakContinuity();
          reading = const SectionReading(SectionPhase.degraded);
          _changed();
        }
      },
    );
    await refresh();
  }

  Future<void> refresh() async {
    if (_closed || demo) return;
    if (busy) {
      _refreshPending = true;
      return;
    }
    await _run(() async {
      final wasRunning = running;
      final previousPermission = access.permission;
      final previousIssue = _permissionIssue;
      await _sync();
      if (wasRunning && !running) {
        issue = access.precise ? Issue.stopped : _permissionIssue;
      } else if (access.permission != previousPermission &&
          (issue == previousIssue || issue == Issue.locationTimeout)) {
        issue = access.precise ? null : _permissionIssue;
      }
    }, clearIssue: false);
  }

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
    _smoother.reset();
    _tripSpeed.reset();
    _engine = SectionEngine(catalog);
    reading = const SectionReading(SectionPhase.idle);
  }

  Future<bool> _requestLocation() async {
    if (await port.request('requestPermission') == 'timeout') {
      issue = Issue.locationTimeout;
      return false;
    }
    if (_closed) return false;
    access = await port.snapshot();
    return !_closed;
  }

  Future<bool> _requestLocationIfAvailable() async {
    access = await port.snapshot();
    if (_closed) return false;
    return access.permission != 'denied' || await _requestLocation();
  }

  Future<bool> _precise() async {
    if (!await _requestLocationIfAvailable()) return false;
    if (!access.precise) issue = _permissionIssue;
    return access.precise && !_closed;
  }

  Future<void> requestOnboardingPermissions() => _run(() async {
    if (!await _requestLocationIfAvailable()) return;
    if (!access.notifications) {
      await port.request('requestNotifications');
      access = await port.snapshot();
    }
    alerts = access.notifications;
  });

  Future<void> manageLocation() => _run(() async {
    if (active) return;
    await _sync();
    if (active || _closed) return;
    if (access.permission == 'denied') {
      if (!await _requestLocation()) return;
      if (!access.precise) issue = _permissionIssue;
    } else {
      await port.request('openAppSettings');
    }
  });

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
  Future<void> openSettings() => _run(() async {
    await port.request('openAppSettings');
  });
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
      _engine.breakContinuity();
      _smoother.reset();
      reading = const SectionReading(SectionPhase.degraded, reason: 'timeout');
      _record('timeout');
      _changed();
      unawaited(refresh());
    });
  }

  void _event(TrackingEvent e, {bool replayed = false}) {
    if (_closed || demo) return;
    if (e.authorizationChanged) {
      if (!replayed) unawaited(refresh());
      return;
    }
    if (e.session != _id) {
      if (!busy && !replayed) unawaited(refresh());
      return;
    }
    if (e.sequence <= _last) return;
    if (e.sequence != _last + 1) {
      _record('event gap');
      _engine = SectionEngine(catalog);
      _smoother.reset();
      _tripSpeed.breakContinuity();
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
    final now = DateTime.now().millisecondsSinceEpoch;
    final age = now - fix.timestampMs;
    _record(
      'fix #$_last age=${age}ms ±${fix.accuracyMeters.round()}m replay=$replayed',
    );
    final fresh = age >= 0 && age <= 3000;
    if (fresh) _watch();
    if (running) _tripSpeed.add(fix, nowMs: now);
    _process(fix, canNotify: !replayed, nowMs: now);
    if (internal && !replayed && fresh) _backgroundProbe(age);
  }

  void _process(PositionFix fix, {required bool canNotify, int? nowMs}) {
    reading = _engine.add(fix, nowMs: nowMs);
    if (reading.currentKmh != null) {
      _smoother.add(reading.currentKmh!);
    } else if (reading.phase == SectionPhase.degraded) {
      _smoother.reset();
    }
    _record(
      '${demo ? "demo" : "live"} ${reading.phase.name} ${reading.reason}',
    );
    if (!demo &&
        canNotify &&
        reading.phase == SectionPhase.completed &&
        reading.averageKmh != null &&
        reading.limitKmh != null) {
      _recordSeq += 1;
      final now = DateTime.now();
      unawaited(
        history.add(
          DriveHistoryRecord(
            id: '${now.microsecondsSinceEpoch}_$_recordSeq',
            sectionId: reading.sectionId ?? '',
            highway: reading.highway ?? '',
            sectionName: reading.sectionName ?? '',
            direction: reading.direction ?? '',
            averageSpeedKmh: reading.averageKmh!,
            speedLimitKmh: reading.limitKmh!.round(),
            lengthMeters: reading.lengthMeters?.round() ?? 0,
            durationSeconds: reading.elapsedSeconds?.round() ?? 0,
            completedAt: now,
          ),
        ),
      );
    }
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
