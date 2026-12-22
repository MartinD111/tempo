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

  double? _project(PositionFix fix) {
    final p = _xy(fix._point);
    double? along;
    var best = double.infinity;
    for (final leg in _legs) {
      final d = p - leg.start;
      final v = leg.vector;
      final t = (d.dot(v) / v.dot(v)).clamp(0.0, 1.0);
      final error = (d - _XY(v.x * t, v.y * t)).length;
      if (error + fix.accuracyMeters > 14) continue;
      if (fix.speedMps > 0) {
        final h = fix.headingDeg;
        final bearing = math.atan2(v.x, v.y) * 180 / math.pi;
        if (!(h >= 0 && h < 360) ||
            ((h - bearing + 180) % 360 - 180).abs() > 45) {
          continue;
        }
      }
      final offset = leg.offset + t * v.length;
      if (along != null && (along - offset).abs() > 30) return null;
      if (error < best) {
        best = error;
        along = offset;
      }
    }
    if (along == null) return null;
    final progress = (along - _entryMeters) * _scale;
    // Snap only numerical noise at exact line hits.
    if (progress.abs() < 1e-6) return 0;
    if ((progress - lengthMeters).abs() < 1e-6) return lengthMeters;
    return progress;
  }
}
