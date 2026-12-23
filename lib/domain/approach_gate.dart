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

  final List<ApproachTarget> _targets;
  // Distances to every target, reaching just past the trend window.
  final _history = <({int time, List<double> distances})>[];
  // Since when, and from where, the car has not reached driving speed.
  ({int since, GeoPoint at})? _slow;

  ApproachResult add(PositionFix fix) {
    if (!fix._hasReportedPosition || fix.accuracyMeters > _maxAccuracyMeters) {
      return _keep('inaccurate');
    }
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
