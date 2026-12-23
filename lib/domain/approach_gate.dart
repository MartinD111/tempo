part of 'section_engine.dart';

enum ApproachDecision { keep, start, abandon }

typedef ApproachResult = ({
  ApproachDecision decision,
  String? sectionId,
  String reason,
});

/// Decides what a wake becomes: keep waiting, start the drive or give up.
/// Uses sensor time, so replayed fixes give the same answers as live ones.
final class ApproachGate {
  ApproachGate(List<ApproachTarget> targets)
    : _targets = List.unmodifiable(targets);

  static const _maxAccuracyMeters = 50.0;
  static const _farMeters = 15000.0;
  static const _nearMeters = 4000.0;
  static const _startMeters = 700.0;
  static const _movingMps = 8.0;
  static const _parkedMs = 300000;
  static const _parkedSpreadMeters = 200.0;
  static const _trendMs = 120000;
  static const _trendMeters = 300.0;
  static const _blindMs = 180000;

  final List<ApproachTarget> _targets;
  // Distances to every target, reaching just past the trend window.
  final _history = <({int time, List<double> distances})>[];
  // Since when, and from where, the car has not reached driving speed.
  ({int since, GeoPoint at})? _slow;
  // Since when no fix has been good enough to judge anything by.
  int? _blindSince;

  ApproachResult add(PositionFix fix) {
    if (!fix._hasReportedPosition || fix.accuracyMeters > _maxAccuracyMeters) {
      // Indoors or in a garage no fix ever qualifies, so this needs its own end.
      final since = _blindSince ??= fix._time;
      return fix._time - since >= _blindMs
          ? _abandon('noFix')
          : _keep('inaccurate');
    }
    _blindSince = null;
    final now = fix._time;
    final distances = [
      for (final target in _targets) _meters(fix._point, target.entry),
    ];
    if (distances.every((d) => d > _farMeters)) return _abandon('far');

    _history.add((time: now, distances: distances));
    while (_history.length > 1 && _history[1].time <= now - _trendMs) {
      _history.removeAt(0);
    }

    final moving = fix._hasSpeed && fix.speedMps >= _movingMps;
    final slow = _slow;
    if (moving) {
      _slow = null;
    } else if (slow == null ||
        _meters(slow.at, fix._point) >= _parkedSpreadMeters) {
      // A jam still advances. Only staying in one place counts as parked.
      _slow = (since: now, at: fix._point);
    }

    if (moving && fix._hasHeading) {
      for (var i = 0; i < _targets.length; i++) {
        final turn =
            (fix.headingDeg - _targets[i].headingDeg + 180) % 360 - 180;
        if (distances[i] <= _startMeters && turn.abs() <= 45) {
          return (
            decision: ApproachDecision.start,
            sectionId: _targets[i].sectionId,
            reason: 'portal',
          );
        }
      }
    }

    if (distances.any((d) => d <= _nearMeters)) {
      final since = _slow?.since;
      return since != null && now - since >= _parkedMs
          ? _abandon('stopped')
          : _keep('near');
    }

    final oldest = _history.first;
    if (now - oldest.time < _trendMs) return _keep('waiting');
    for (var i = 0; i < distances.length; i++) {
      if (oldest.distances[i] - distances[i] >= _trendMeters) {
        return _keep('closing');
      }
    }
    return _abandon('away');
  }

  static ApproachResult _keep(String reason) =>
      (decision: ApproachDecision.keep, sectionId: null, reason: reason);

  static ApproachResult _abandon(String reason) =>
      (decision: ApproachDecision.abandon, sectionId: null, reason: reason);

  static double _meters(GeoPoint a, GeoPoint b) {
    const perDegree = math.pi * 6371000 / 180;
    final north = (b.latitude - a.latitude) * perDegree;
    final east =
        (b.longitude - a.longitude) *
        perDegree *
        math.cos(a.latitude * math.pi / 180);
    return math.sqrt(north * north + east * east);
  }
}

/// Decides when a drive is over: after its section, or when nothing comes.
final class AutoDriveEnd {
  AutoDriveEnd({this.section});

  static const _afterResultMs = 15000;
  static const _idleMs = 300000;
  static const _unmeasuredMs = 900000;
  static const _blindMs = 1800000;
  static const _atExitMeters = 200.0;
  static const _pastExitMeters = 300.0;
  static const _pastUnmeasuredExitMeters = 1000.0;

  /// The section being driven. Unknown for an adopted drive.
  final RoadSection? section;
  int? _startedAt;
  int? _engagedAt;
  int? _completedAt;
  int? _seenAt;
  bool _atExit = false;

  /// Why the drive is over, or null while it goes on.
  String? add(PositionFix fix, SectionPhase phase) {
    final now = fix._time;
    final started = _startedAt ??= now;
    _engagedAt ??= now;
    if (phase == SectionPhase.approaching ||
        phase == SectionPhase.measuring ||
        phase == SectionPhase.warning) {
      _engagedAt = now;
      _completedAt = null;
    } else if (phase == SectionPhase.completed) {
      _completedAt ??= now;
    }

    final completed = _completedAt;
    if (completed != null) {
      return now - completed >= _afterResultMs ? 'completed' : null;
    }

    // The measurement can miss the exit, or be off for this section. The
    // position alone still shows that the car has left it behind.
    final driven = section;
    final measured = driven?.measurementEnabled ?? true;
    if (driven != null && _leftBehind(driven, fix) && _engagedAt != now) {
      return 'passed';
    }
    if (!measured) return now - started >= _unmeasuredMs ? 'timeout' : null;

    if (phase != SectionPhase.degraded) _seenAt = now;
    if (now - (_seenAt ??= now) >= _blindMs) return 'lost';

    // Unreliable GPS, as in a tunnel, is no evidence that the drive is over.
    final trusted =
        phase == SectionPhase.idle || phase == SectionPhase.missedEntry;
    return trusted && now - _engagedAt! >= _idleMs ? 'idle' : null;
  }

  bool _leftBehind(RoadSection driven, PositionFix fix) {
    if (!fix._hasReportedPosition ||
        fix.accuracyMeters > ApproachGate._maxAccuracyMeters) {
      return false;
    }
    final exit = GeoPoint(
      (driven.exit.a.latitude + driven.exit.b.latitude) / 2,
      (driven.exit.a.longitude + driven.exit.b.longitude) / 2,
    );
    final distance = ApproachGate._meters(fix._point, exit);
    if (distance <= _atExitMeters) _atExit = true;
    return _atExit &&
        distance >
            (driven.measurementEnabled
                ? _pastExitMeters
                : _pastUnmeasuredExitMeters);
  }
}
