import 'dart:convert';
import 'dart:math' as math;

part 'approach_gate.dart';
part 'demo_route.dart';
part 'road_section.dart';
part 'section_catalog.dart';
part 'section_math.dart';
part 'trip_speed_average.dart';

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

  bool get _hasReportedPosition =>
      _point._valid && accuracyMeters.isFinite && accuracyMeters > 0;
  bool get _hasPosition => _hasReportedPosition && accuracyMeters <= 12;
  static const _maxSpeedMps = 70;
  static const _maxReceiptAgeMs = 3000;
  bool get _hasSpeed => speedMps >= 0 && speedMps <= _maxSpeedMps;
  bool get _hasHeading => headingDeg >= 0 && headingDeg < 360;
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

  SectionReading _offset(double offset) {
    final current = currentKmh;
    final average = averageKmh;
    if (offset == 0 || (current == null && average == null)) return this;
    return SectionReading(
      phase,
      reason: reason,
      currentKmh: current == null ? null : _shown(current, offset),
      averageKmh: average == null ? null : _shown(average, offset),
      remainingMeters: remainingMeters,
      limitKmh: limitKmh,
      progress: progress,
      alert: alert,
      crossingMs: crossingMs,
      sectionId: sectionId,
      sectionName: sectionName,
      highway: highway,
      direction: direction,
      entryLabel: entryLabel,
      exitLabel: exitLabel,
      lengthMeters: lengthMeters,
      elapsedSeconds: elapsedSeconds,
      hasTunnels: hasTunnels,
    );
  }
}

/// Added to every speed the app shows, stores or warns on.
const speedOffsetKmh = 2.5;

/// The whole number the driver sees: tenths up to .5 go down, .6 and up go up.
int roundKmh(double kmh) => ((kmh * 10 + 1e-6).floor() + 4) ~/ 10;

/// A standstill stays at zero, matching the display smoother's deadband.
double _shown(double kmh, double offset) => kmh < 1.5 ? kmh : kmh + offset;

/// One instance per drive, one independent crossing history per direction.
final class SectionEngine {
  SectionEngine(List<RoadSection> sections, {this.offsetKmh = 0})
    : _sections = List.unmodifiable(sections),
      _trackers = sections
          .where((section) => section.measurementEnabled)
          .map((section) => _Tracker(section, offsetKmh))
          .toList(growable: false);

  final double offsetKmh;
  final List<RoadSection> _sections;
  final List<_Tracker> _trackers;
  PositionFix? _last;
  double? _lastCourse;

  SectionReading _reject(String reason) {
    for (final section in _trackers) {
      section.reset();
    }
    _last = null;
    return SectionReading(SectionPhase.degraded, reason: reason);
  }

  /// Invalidates gate interpolation after a delivery timeout. The next sensor
  /// time, rather than the UI timer, decides whether the section can resume.
  void breakContinuity() {
    for (final tracker in _trackers) {
      tracker.breakBoundary();
    }
  }

  SectionReading add(PositionFix fix, {int? nowMs}) =>
      _add(fix, nowMs: nowMs)._offset(offsetKmh);

  SectionReading _add(PositionFix fix, {int? nowMs}) {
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
    final receiptAge = fix.receivedMs - fix.timestampMs;
    final age = (nowMs ?? fix.receivedMs) - fix.timestampMs;
    if (fix._time < 0 || age < 0 || receiptAge < 0) return _reject('clock');
    _last = fix;

    // Late samples advance the observed clock but cannot match the route.
    String? rejection;
    if (nowMs != null && age > 3000) {
      rejection = 'late';
    } else if (receiptAge > PositionFix._maxReceiptAgeMs) {
      rejection = 'stale';
    } else if (!fix._hasPosition) {
      rejection = 'accuracy';
    }
    if (rejection != null) {
      final coarse = rejection == 'accuracy' && fix._hasReportedPosition;
      for (final tracker in _trackers) {
        tracker.degrade(fix._time, coarseFix: coarse ? fix : null);
      }
      return SectionReading(
        SectionPhase.degraded,
        reason: rejection,
        currentKmh:
            rejection == 'accuracy' && fix._point._valid && fix._hasSpeed
            ? fix.speedMps * 3.6
            : null,
      );
    }

    if (fix._hasSpeed && fix.speedMps > 0 && fix._hasHeading) {
      _lastCourse = fix.headingDeg;
    }
    final candidates = <({_Tracker tracker, SectionReading reading})>[];
    for (final tracker in _trackers) {
      final reading = tracker.add(fix, lastCourse: _lastCourse);
      if (reading?.reason == 'ambiguous') return _reject('ambiguous');
      if (reading != null) candidates.add((tracker: tracker, reading: reading));
    }
    if (candidates.isEmpty) {
      if (!fix._hasSpeed) {
        return const SectionReading(SectionPhase.degraded, reason: 'speed');
      }
      return SectionReading(
        SectionPhase.idle,
        currentKmh: fix.speedMps * 3.6,
        reason: _trackers.isEmpty ? 'catalogEmpty' : 'offRoute',
      );
    }
    // A following approach may overlap the previous section's exit.
    final active = candidates.where(
      (candidate) => candidate.reading.phase != SectionPhase.approaching,
    );
    if (active.length == 2) {
      // If the same sample brackets consecutive gates, keep the second
      // timer running and report the first result without double-alerting.
      final end = active.where((c) => c.reading.alert == 'exit').firstOrNull;
      final start = active.where((c) => c.reading.alert == 'enter').firstOrNull;
      if (end != null &&
          start != null &&
          end.reading.crossingMs! <= start.reading.crossingMs! + 0.001) {
        if (_hasCompetitor(fix, end.tracker, following: start.tracker)) {
          return _reject('ambiguous');
        }
        return end.reading;
      }
    }
    if (active.length > 1) return _reject('ambiguous');
    final (tracker: tracker, reading: reading) =
        active.firstOrNull ?? candidates.last;
    if ((tracker._enteredMs != null ||
            reading.phase == SectionPhase.completed) &&
        _hasCompetitor(fix, tracker)) {
      return _reject('ambiguous');
    }
    return reading;
  }

  bool _hasCompetitor(
    PositionFix fix,
    _Tracker selected, {
    _Tracker? following,
  }) {
    // A direction awaiting portal verification can still overlap another road.
    return _sections.any(
      (section) =>
          section != selected.section &&
          section != following?.section &&
          section._couldBeInterior(fix, lastCourse: _lastCourse),
    );
  }
}

typedef _Sample = ({PositionFix fix, double meters});

final class _Tracker {
  _Tracker(this.section, this.offsetKmh);

  final RoadSection section;
  final double offsetKmh;
  static const _graceMs = 4000;
  static const _gapMs = 120000;
  // How far past the exit a fix is matched as leniently as inside the section.
  static const _pastExitMeters = 60.0;
  // The 2.9 km Trojane tunnel alone takes over two minutes at 80 km/h.
  static const _tunnelGapMs = 300000;

  /// A road that cannot be left, where losing the signal is normal.
  bool get _closedTunnels => section.hasTunnels && section.unambiguous;
  int get _gapLimitMs => _closedTunnels ? _tunnelGapMs : _gapMs;

  _Sample? _previous;
  double? _enteredMs;
  bool _warning = false;
  bool _boundaryReady = false;
  bool _qualityInterrupted = false;

  void reset() {
    _previous = null;
    _enteredMs = null;
    _warning = false;
    _boundaryReady = false;
    _qualityInterrupted = false;
  }

  void breakBoundary() {
    _boundaryReady = false;
    if (_enteredMs == null) _previous = null;
  }

  void degrade(int time, {PositionFix? coarseFix}) {
    breakBoundary();
    final trusted = _previous;
    // In a closed tunnel section a coarse fix may keep the timer alive, as
    // long as it can still be on the route. It never moves a gate crossing.
    final bridging = coarseFix != null && _enteredMs != null && _closedTunnels;
    if (trusted == null ||
        time - trusted.fix._time > (bridging ? _tunnelGapMs : _graceMs)) {
      reset();
      return;
    }
    if (coarseFix != null) {
      final elapsedSeconds = (time - trusted.fix._time) / 1000;
      final accuracy = trusted.fix.accuracyMeters;
      // In a closed tunnel a coarse course is noise and the road cannot be
      // left, so only the position has to fit.
      if (!section._canFollow(
        coarseFix,
        courseMatters: !bridging,
        fromMeters: trusted.meters - math.max(5, accuracy),
        toMeters:
            trusted.meters +
            elapsedSeconds * PositionFix._maxSpeedMps +
            accuracy,
      )) {
        reset();
        return;
      }
    }
    if (!bridging) _qualityInterrupted = true;
  }

  SectionReading _lost(String reason) {
    reset();
    return SectionReading(SectionPhase.degraded, reason: reason);
  }

  SectionReading? add(PositionFix fix, {double? lastCourse}) {
    final entered = _enteredMs != null;
    // The first fixes out of a tunnel often lack a speed or a course. They say
    // nothing either way, so on a closed road wait for a complete one.
    final incomplete = !fix._hasSpeed || (fix.speedMps > 0 && !fix._hasHeading);
    if (entered && _closedTunnels && incomplete) {
      degrade(fix._time, coarseFix: fix);
      return SectionReading(
        SectionPhase.degraded,
        reason: fix._hasSpeed ? 'heading' : 'speed',
        currentKmh: fix._hasSpeed ? fix.speedMps * 3.6 : null,
      );
    }
    final (meters: distance, reason: reason) = section._project(
      fix,
      allowInteriorMatch: entered,
      lastCourse: lastCourse,
      pastExitMeters: _pastExitMeters,
    );
    if (distance == null) {
      if (reason == 'ambiguous') return _lost(reason);
      if (entered) return _lost(reason);
      reset();
      return null;
    }

    final previous = _previous;
    final boundary = _boundaryReady ? previous : null;
    final current = (fix: fix, meters: distance);
    var tunnelGap = false;
    if (previous != null) {
      final elapsed = fix._time - previous.fix._time;
      final delta = distance - previous.meters;
      if (delta < -math.max(5, fix.accuracyMeters) ||
          delta >
              elapsed / 1000 * PositionFix._maxSpeedMps +
                  fix.accuracyMeters +
                  previous.fix.accuracyMeters) {
        return _lost('outlier');
      }
      if (elapsed > _graceMs) {
        if (_qualityInterrupted ||
            elapsed > _gapLimitMs ||
            !section.unambiguous ||
            reason == 'weakProjection' ||
            !fix._hasSpeed ||
            distance <= 0 ||
            distance >= section.lengthMeters) {
          return _lost('gap');
        }
        tunnelGap = true;
      }
    }
    if (!fix._hasSpeed || reason == 'weakProjection') {
      degrade(fix._time);
      return entered
          ? SectionReading(
              SectionPhase.degraded,
              reason: fix._hasSpeed ? reason : 'speed',
              currentKmh: fix._hasSpeed ? fix.speedMps * 3.6 : null,
            )
          : null;
    }
    if (entered &&
        boundary == null &&
        (distance <= 0 || distance >= section.lengthMeters)) {
      return _lost('gap');
    }
    _previous = current;
    _boundaryReady = true;
    _qualityInterrupted = false;
    if (tunnelGap) {
      return SectionReading(
        SectionPhase.degraded,
        reason: 'gap',
        currentKmh: fix.speedMps * 3.6,
      );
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
      final entry = _crossing(boundary, current, 0, section.entry);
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
      if (boundary != null &&
          boundary.meters < length &&
          !_exceedsError(boundary, current)) {
        // Too slow to tell movement from GPS error. Keep the fix before the
        // exit and decide with the next one, within the ordinary gap limit.
        _previous = boundary;
        return SectionReading(
          SectionPhase.degraded,
          reason: 'exitPending',
          currentKmh: fix.speedMps * 3.6,
        );
      }
      final exit = _crossing(boundary, current, length, section.exit);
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
    _warning =
        limit != null &&
        roundKmh(_shown(highest, offsetKmh)) > limit - (_warning ? 4 : 0);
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

  static bool _exceedsError(_Sample before, _Sample after) =>
      after.meters - before.meters >
      math.max(before.fix.accuracyMeters, after.fix.accuracyMeters);

  double? _crossing(_Sample? before, _Sample after, double at, Gate gate) {
    if (before == null || before.meters >= at || after.meters < at) return null;
    final delta = after.meters - before.meters;
    if (!_exceedsError(before, after) ||
        (before.fix.speedMps == 0 && after.fix.speedMps == 0) ||
        !section._intersects(before.fix._point, after.fix._point, gate)) {
      return null;
    }
    return before.fix._time +
        (after.fix._time - before.fix._time) * (at - before.meters) / delta;
  }
}
