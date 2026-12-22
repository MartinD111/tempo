import 'dart:convert';
import 'dart:math' as math;

part 'demo_route.dart';
part 'road_section.dart';
part 'section_catalog.dart';
part 'section_math.dart';

/// Times are milliseconds. Speed is ground speed, heading clockwise from north.
/// Use one clock domain for an entire drive and discard it on process restart.
final class PositionFix {
  const PositionFix({
    required this.latitude,
    required this.longitude,
    required this.speedMps,
    required this.headingDeg,
    required this.accuracyMeters,
    required this.timestampMs,
    required this.receivedMs,
    this.monotonicMs,
  });

  final double latitude;
  final double longitude;
  final double speedMps;
  final double headingDeg;
  final double accuracyMeters;
  final int timestampMs;
  final int receivedMs;
  final int? monotonicMs;

  int get _time => monotonicMs ?? timestampMs;
  GeoPoint get _point => GeoPoint(latitude, longitude);

  String? get _rejection {
    final age = receivedMs - timestampMs;
    if (age < 0 || age > 3000) return 'stale';
    if (!_point._valid || !(accuracyMeters > 0 && accuracyMeters <= 12)) {
      return 'accuracy';
    }
    if (!(speedMps >= 0 && speedMps <= 70)) return 'speed';
    if (_time < 0) return 'clock';
    return null;
  }
}

enum SectionPhase {
  idle,
  approaching,
  measuring,
  warning,
  completed,
  missedEntry,
  degraded,
}

final class SectionReading {
  const SectionReading(
    this.phase, {
    this.reason = 'idle',
    this.currentKmh,
    this.averageKmh,
    this.remainingMeters,
    this.limitKmh,
    this.progress,
    this.alert,
    this.crossingMs,
    this.sectionId,
    this.sectionName,
    this.highway,
    this.direction,
    this.entryLabel,
    this.exitLabel,
    this.lengthMeters,
    this.elapsedSeconds,
    this.hasTunnels = false,
  });

  final SectionPhase phase;
  final String reason;
  final double? currentKmh;
  final double? averageKmh;
  final double? remainingMeters;
  final double? limitKmh;
  final double? progress;
  final String? alert;

  /// Interpolated sensor time, using the same clock as the drive's fixes.
  final double? crossingMs;
  final String? sectionId;
  final String? sectionName;
  final String? highway;
  final String? direction;
  final String? entryLabel;
  final String? exitLabel;
  final double? lengthMeters;
  final double? elapsedSeconds;
  final bool hasTunnels;
}

/// One instance per drive, one independent crossing history per direction.
final class SectionEngine {
  SectionEngine(List<RoadSection> sections)
    : _trackers = sections.map(_Tracker.new).toList(growable: false);

  final List<_Tracker> _trackers;
  PositionFix? _last;

  SectionReading _reject(String reason) {
    for (final section in _trackers) {
      section.reset();
    }
    _last = null;
    return SectionReading(SectionPhase.degraded, reason: reason);
  }

  SectionReading add(PositionFix fix) {
    final last = _last;
    if (last != null) {
      if (fix.timestampMs == last.timestampMs &&
          fix.monotonicMs == last.monotonicMs &&
          fix.latitude == last.latitude &&
          fix.longitude == last.longitude) {
        return const SectionReading(SectionPhase.degraded, reason: 'duplicate');
      }
      final elapsed = fix._time - last._time;
      final wall = fix.timestampMs - last.timestampMs;
      if ((fix.monotonicMs == null) != (last.monotonicMs == null) ||
          elapsed <= 0 ||
          wall <= 0 ||
          (elapsed - wall).abs() > 1000) {
        return _reject('clock');
      }
    }
    final rejection = fix._rejection;
    if (rejection != null) return _reject(rejection);
    _last = fix;
    final candidates = <SectionReading>[];
    for (final tracker in _trackers) {
      final reading = tracker.add(fix);
      if (reading != null) candidates.add(reading);
    }
    if (candidates.isEmpty) {
      return SectionReading(
        SectionPhase.idle,
        currentKmh: fix.speedMps * 3.6,
        reason: _trackers.isEmpty ? 'catalogEmpty' : 'offRoute',
      );
    }
    // A following approach may overlap the previous section's exit.
    final active = candidates.where((r) => r.phase != SectionPhase.approaching);
    if (active.length == 2) {
      // If the same sample brackets consecutive gates, keep the second
      // timer running and report the first result without double-alerting.
      final end = active.where((r) => r.alert == 'exit').firstOrNull;
      final start = active.where((r) => r.alert == 'enter').firstOrNull;
      if (end != null &&
          start != null &&
          end.crossingMs! <= start.crossingMs! + 0.001) {
        return end;
      }
    }
    if (active.length > 1) return _reject('ambiguous');
    return active.firstOrNull ?? candidates.last;
  }
}

typedef _Sample = ({PositionFix fix, double meters});

final class _Tracker {
  _Tracker(this.section);

  final RoadSection section;
  _Sample? _previous;
  double? _enteredMs;
  bool _warning = false;

  void reset() {
    _previous = null;
    _enteredMs = null;
    _warning = false;
  }

  SectionReading _lost(String reason) {
    reset();
    return SectionReading(SectionPhase.degraded, reason: reason);
  }

  SectionReading? add(PositionFix fix) {
    final distance = section._project(fix);
    final previous = _previous;
    if (distance == null) {
      if (_enteredMs != null) return _lost('routeLost');
      reset();
      return null;
    }
    final current = (fix: fix, meters: distance);
    _previous = current;
    if (previous != null) {
      final dt = (fix._time - previous.fix._time) / 1000;
      final delta = distance - previous.meters;
      if (delta < -math.max(5, fix.accuracyMeters) ||
          delta > dt * 70 + fix.accuracyMeters + previous.fix.accuracyMeters) {
        return _lost('outlier');
      }
      if (dt > 4) {
        // Bound even the closed-route exception to two minutes.
        if (dt > 120 ||
            !section.unambiguous ||
            distance >= section.lengthMeters) {
          return _lost('gap');
        }
        // Never interpolate a boundary across a tunnel, even on a closed road.
        return const SectionReading(SectionPhase.degraded, reason: 'gap');
      }
    }
    if (distance < 0) {
      if (_enteredMs != null) return _lost('reversed');
      return SectionReading(
        SectionPhase.approaching,
        reason: 'approach',
        currentKmh: fix.speedMps * 3.6,
        limitKmh: section.limitKmh,
        remainingMeters: -distance,
        sectionId: section.id,
        sectionName: section.name,
        highway: section.highway,
        direction: section.direction,
        entryLabel: section.entryLabel,
        exitLabel: section.exitLabel,
        lengthMeters: section.lengthMeters,
        hasTunnels: section.hasTunnels,
      );
    }
    final length = section.lengthMeters;
    if (_enteredMs == null) {
      if (distance >= length) return null;
      final entry = _crossing(previous, current, 0, section.entry);
      if (entry == null) {
        return SectionReading(
          SectionPhase.missedEntry,
          reason: 'missingEntry',
          currentKmh: fix.speedMps * 3.6,
          sectionId: section.id,
          sectionName: section.name,
          highway: section.highway,
          direction: section.direction,
          entryLabel: section.entryLabel,
          exitLabel: section.exitLabel,
          lengthMeters: section.lengthMeters,
          hasTunnels: section.hasTunnels,
        );
      }
      _enteredMs = entry;
      return SectionReading(
        SectionPhase.measuring,
        reason: 'entry',
        alert: 'enter',
        crossingMs: entry,
        progress: distance / length,
        currentKmh: fix.speedMps * 3.6,
        remainingMeters: length - distance,
        limitKmh: section.limitKmh,
        sectionId: section.id,
        sectionName: section.name,
        highway: section.highway,
        direction: section.direction,
        entryLabel: section.entryLabel,
        exitLabel: section.exitLabel,
        lengthMeters: section.lengthMeters,
        elapsedSeconds: 0.0,
        hasTunnels: section.hasTunnels,
      );
    }
    final entryTime = _enteredMs!;
    if (distance >= length) {
      final exit = _crossing(previous, current, length, section.exit);
      if (exit == null || exit <= entryTime) return _lost('missingExit');
      reset();
      return SectionReading(
        SectionPhase.completed,
        reason: 'exit',
        alert: 'exit',
        crossingMs: exit,
        currentKmh: fix.speedMps * 3.6,
        limitKmh: section.limitKmh,
        averageKmh: 3600 * length / (exit - entryTime),
        remainingMeters: 0,
        progress: 1,
        sectionId: section.id,
        sectionName: section.name,
        highway: section.highway,
        direction: section.direction,
        entryLabel: section.entryLabel,
        exitLabel: section.exitLabel,
        lengthMeters: section.lengthMeters,
        elapsedSeconds: (exit - entryTime) / 1000.0,
        hasTunnels: section.hasTunnels,
      );
    }
    final elapsed = fix._time - entryTime;
    final average = elapsed >= 1000 && distance >= 10
        ? 3600 * distance / elapsed
        : null;
    final limit = section.limitKmh;
    final speed = fix.speedMps * 3.6;
    final previousWarning = _warning;
    final highest = math.max(speed, average ?? 0);
    _warning = limit != null && highest > limit - (_warning ? 4 : 0);
    return SectionReading(
      _warning ? SectionPhase.warning : SectionPhase.measuring,
      reason: _warning ? 'overLimit' : 'measuring',
      alert: _warning && !previousWarning ? 'warning' : null,
      currentKmh: speed,
      averageKmh: average,
      progress: distance / length,
      remainingMeters: length - distance,
      limitKmh: limit,
      sectionId: section.id,
      sectionName: section.name,
      highway: section.highway,
      direction: section.direction,
      entryLabel: section.entryLabel,
      exitLabel: section.exitLabel,
      lengthMeters: section.lengthMeters,
      elapsedSeconds: elapsed / 1000.0,
      hasTunnels: section.hasTunnels,
    );
  }

  double? _crossing(_Sample? before, _Sample after, double at, Gate gate) {
    if (before == null || before.meters >= at || after.meters < at) return null;
    final delta = after.meters - before.meters;
    if (delta <=
            math.max(before.fix.accuracyMeters, after.fix.accuracyMeters) ||
        (before.fix.speedMps == 0 && after.fix.speedMps == 0) ||
        !section._intersects(before.fix._point, after.fix._point, gate)) {
      return null;
    }
    return before.fix._time +
        (after.fix._time - before.fix._time) * (at - before.meters) / delta;
  }
}
