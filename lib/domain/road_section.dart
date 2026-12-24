part of 'section_engine.dart';

final class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
  bool get _valid => latitude.abs() <= 90 && longitude.abs() <= 180;
}

final class Gate {
  const Gate(this.a, this.b);
  final GeoPoint a;
  final GeoPoint b;
}

final class _XY {
  const _XY(this.x, this.y);
  final double x;
  final double y;

  _XY operator -(_XY b) => _XY(x - b.x, y - b.y);
  double dot(_XY b) => x * b.x + y * b.y;
  double cross(_XY b) => x * b.y - y * b.x;
  double get length => math.sqrt(dot(this));
}

final class _Segment {
  _Segment(this.start, _XY end, this.offset) : vector = end - start;
  final _XY start;
  final _XY vector;
  final double offset;

  bool alignsWith(double heading) => _turn(heading) <= 45;

  /// Runs the other way, as the opposite carriageway does.
  bool opposes(double heading) => _turn(heading) > 90;

  double _turn(double heading) {
    final bearing = math.atan2(vector.x, vector.y) * 180 / math.pi;
    return ((heading - bearing + 180) % 360 - 180).abs();
  }

  double? crossing(_XY a, _XY b) {
    final gate = b - a;
    final denom = vector.cross(gate);
    if (denom.abs() < 1e-8) return null;
    final t = (a - start).cross(gate) / denom;
    final u = (a - start).cross(vector) / denom;
    if (t < -1e-8 || t > 1 + 1e-8 || u < 0 || u > 1) return null;
    return offset + vector.length * t;
  }
}

/// Where Tempo waits for the driver before a section: the earliest point that
/// counts as the entry, and the direction of travel there.
final class ApproachTarget {
  const ApproachTarget({
    required this.sectionId,
    required this.entry,
    required this.headingDeg,
  });
  final String sectionId;
  final GeoPoint entry;
  final double headingDeg;
}

/// A directional centerline with approach and departure run-out. Gate
/// chainages are calibrated to the verified distance between the two lines.
final class RoadSection {
  RoadSection({
    required this.id,
    required List<GeoPoint> polyline,
    required this.entry,
    required this.exit,
    required this.lengthMeters,
    this.limitKmh,
    this.unambiguous = false,
    this.name = '',
    this.highway = '',
    this.direction = '',
    this.entryLabel = '',
    this.exitLabel = '',
    this.hasTunnels = false,
    this.measurementEnabled = true,
    this.approach,
  }) {
    final limit = limitKmh;
    if (id.trim().isEmpty ||
        !lengthMeters.isFinite ||
        lengthMeters <= 0 ||
        (limit != null && (!limit.isFinite || limit <= 0)) ||
        polyline.length < 2 ||
        [...polyline, entry.a, entry.b, exit.a, exit.b].any((p) => !p._valid)) {
      throw const FormatException('Invalid direction or geometry');
    }
    _origin = polyline.first;
    var offset = 0.0;
    for (var i = 1; i < polyline.length; i++) {
      final leg = _Segment(_xy(polyline[i - 1]), _xy(polyline[i]), offset);
      if (leg.vector.length < 0.01) {
        throw const FormatException('Empty segment');
      }
      _legs.add(leg);
      offset += leg.vector.length;
    }
    _entryMeters = _gateOffset(entry);
    final end = _gateOffset(exit);
    _scale = lengthMeters / (end - _entryMeters);
    if (_entryMeters <= 0 || end >= offset || (_scale - 1).abs() > .1) {
      throw const FormatException('Check gates and calibrated length');
    }
  }

  final String id;
  final Gate entry;
  final Gate exit;
  final double lengthMeters;
  final double? limitKmh;
  final bool unambiguous;
  final String name;
  final String highway;
  final String direction;
  final String entryLabel;
  final String exitLabel;
  final bool hasTunnels;
  final bool measurementEnabled;
  final ApproachTarget? approach;
  static const _strictCorridor = 14.0;
  final _legs = <_Segment>[];
  late final GeoPoint _origin;
  late final double _entryMeters;
  late final double _scale;

  _XY _xy(GeoPoint p) {
    const meters = math.pi * 6371000 / 180;
    return _XY(
      (p.longitude - _origin.longitude) *
          meters *
          math.cos(_origin.latitude * math.pi / 180),
      (p.latitude - _origin.latitude) * meters,
    );
  }

  bool _intersects(GeoPoint a, GeoPoint b, Gate gate) =>
      _Segment(_xy(a), _xy(b), 0).crossing(_xy(gate.a), _xy(gate.b)) != null;

  double _gateOffset(Gate gate) {
    final hits = _legs
        .map((l) => l.crossing(_xy(gate.a), _xy(gate.b)))
        .nonNulls;
    if (hits.isEmpty || (hits.last - hits.first).abs() > 0.01) {
      throw const FormatException('Missing or ambiguous gate');
    }
    return hits.first;
  }

  bool _couldBeInterior(PositionFix fix, {double? lastCourse}) {
    final (meters: meters, reason: reason) = _project(
      fix,
      allowInteriorMatch: true,
      lastCourse: lastCourse,
    );
    return reason == 'ambiguous' ||
        (meters != null && meters > 0 && meters < lengthMeters);
  }

  // A coarse observation can rule out every plausible position on the route.
  // It cannot update the last trusted match or establish a gate crossing.
  bool _canFollow(
    PositionFix fix, {
    required double fromMeters,
    required double toMeters,
    required bool courseMatters,
  }) {
    final fromOffset = _entryMeters + fromMeters / _scale;
    final toOffset = _entryMeters + toMeters / _scale;
    final p = _xy(fix._point);
    for (final leg in _legs) {
      final v = leg.vector;
      final length = v.length;
      final low = math.max(0.0, (fromOffset - leg.offset) / length);
      final high = math.min(1.0, (toOffset - leg.offset) / length);
      if (low > high ||
          (courseMatters &&
              fix._hasSpeed &&
              fix.speedMps > 0 &&
              fix._hasHeading &&
              !leg.alignsWith(fix.headingDeg))) {
        continue;
      }
      final d = p - leg.start;
      final t = (d.dot(v) / v.dot(v)).clamp(low, high);
      final residual = (d - _XY(v.x * t, v.y * t)).length;
      if (residual <= _strictCorridor + fix.accuracyMeters) return true;
    }
    return false;
  }

  /// [lastCourse] is the last course driven. A standing car has none of its
  /// own, but it has not turned around either.
  ({double? meters, String reason}) _project(
    PositionFix fix, {
    required bool allowInteriorMatch,
    double? lastCourse,
    double pastExitMeters = 0,
  }) {
    const laneOffset = 8.0;
    const maxWeakOffset = 16.0;
    final p = _xy(fix._point);
    double? trusted;
    double? weak;
    var bestTrusted = double.infinity;
    var bestWeak = double.infinity;
    var first = double.infinity;
    var last = double.negativeInfinity;
    for (final leg in _legs) {
      final d = p - leg.start;
      final v = leg.vector;
      final t = (d.dot(v) / v.dot(v)).clamp(0.0, 1.0);
      final error = (d - _XY(v.x * t, v.y * t)).length;
      final offset = leg.offset + t * v.length;
      final progress = (offset - _entryMeters) * _scale;
      final strict = error + fix.accuracyMeters <= _strictCorridor;
      final inSection =
          allowInteriorMatch &&
          progress > 0 &&
          progress < lengthMeters + pastExitMeters;
      final canBeInterior =
          inSection &&
          error <= maxWeakOffset &&
          error - fix.accuracyMeters <= laneOffset;
      if (!strict && !canBeInterior) continue;
      if (fix._hasSpeed &&
          fix.speedMps > 0 &&
          (!fix._hasHeading || !leg.alignsWith(fix.headingDeg))) {
        continue;
      }
      if (fix.speedMps == 0 && lastCourse != null && leg.opposes(lastCourse)) {
        continue;
      }
      // Neighboring legs at a vertex normally resolve to nearby chainages.
      // Compare the entire range so a farther, competing leg cannot disappear
      // when a closer projection takes its place as the best match.
      first = math.min(first, offset);
      last = math.max(last, offset);
      if (last - first > 30) return (meters: null, reason: 'ambiguous');
      if (strict || error <= laneOffset) {
        if (error < bestTrusted) {
          bestTrusted = error;
          trusted = progress;
        }
      } else if (error < bestWeak) {
        bestWeak = error;
        weak = progress;
      }
    }
    if (trusted == null) {
      return (
        meters: weak,
        reason: weak == null ? 'routeLost' : 'weakProjection',
      );
    }
    // Snap only numerical noise at exact line hits.
    if (trusted.abs() < 1e-6) trusted = 0;
    if ((trusted - lengthMeters).abs() < 1e-6) trusted = lengthMeters;
    return (meters: trusted, reason: 'matched');
  }
}
