import 'dart:math' as math;

/// Geodesic and angular helpers for highway geofencing and direction filtering.
abstract final class GeoMath {
  static const double _earthRadiusMeters = 6371000.0;

  /// Haversine distance in meters between two WGS84 coordinates.
  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRad(lat1)) *
            math.cos(_toRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  /// Initial forward bearing in degrees `[0, 360)` from point 1 to point 2.
  static double bearingDegrees(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final phi1 = _toRad(lat1);
    final phi2 = _toRad(lat2);
    final dLambda = _toRad(lng2 - lng1);
    final y = math.sin(dLambda) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
    final theta = math.atan2(y, x);
    return (_toDeg(theta) + 360.0) % 360.0;
  }

  /// Smallest absolute angular difference in degrees `[0, 180]`.
  static double angularDifferenceDegrees(double headingA, double headingB) {
    final diff = ((headingA - headingB + 180.0) % 360.0 + 360.0) % 360.0 - 180.0;
    return diff.abs();
  }

  /// Returns true when [driverHeadingDeg] aligns within [toleranceDeg] (±45° default).
  static bool isHeadingAligned(
    double driverHeadingDeg,
    double targetHeadingDeg, {
    double toleranceDeg = 45.0,
  }) {
    if (driverHeadingDeg.isNaN || driverHeadingDeg < 0) return false;
    return angularDifferenceDegrees(driverHeadingDeg, targetHeadingDeg) <=
        toleranceDeg;
  }

  /// Projects `(lat, lng)` onto a polyline of `[lat, lng]` points and returns
  /// the cumulative distance along the polyline in meters, clamped to `[0, totalLength]`.
  static double progressAlongPolylineMeters(
    double lat,
    double lng,
    List<List<double>> polyline,
    double nominalLengthMeters,
  ) {
    if (polyline.length < 2) return 0.0;

    double bestDistSq = double.infinity;
    double bestProgressOnPoly = 0.0;
    double polyTotalLength = 0.0;

    // Local equirectangular scaling around the reference latitude.
    final refLatRad = _toRad(polyline.first[0]);
    const metersPerDegLat = 111132.92;
    final metersPerDegLng = 111319.49 * math.cos(refLatRad);

    double toX(double lo) => (lo - polyline.first[1]) * metersPerDegLng;
    double toY(double la) => (la - polyline.first[0]) * metersPerDegLat;

    final px = toX(lng);
    final py = toY(lat);

    for (var i = 0; i < polyline.length - 1; i++) {
      final ax = toX(polyline[i][1]);
      final ay = toY(polyline[i][0]);
      final bx = toX(polyline[i + 1][1]);
      final by = toY(polyline[i + 1][0]);

      final abx = bx - ax;
      final aby = by - ay;
      final segLenSq = abx * abx + aby * aby;
      final segLen = math.sqrt(segLenSq);

      final t = segLenSq > 0
          ? (((px - ax) * abx + (py - ay) * aby) / segLenSq).clamp(0.0, 1.0)
          : 0.0;

      final projX = ax + t * abx;
      final projY = ay + t * aby;
      final dx = px - projX;
      final dy = py - projY;
      final distSq = dx * dx + dy * dy;

      if (distSq < bestDistSq) {
        bestDistSq = distSq;
        bestProgressOnPoly = polyTotalLength + t * segLen;
      }

      polyTotalLength += segLen;
    }

    if (polyTotalLength <= 0) return 0.0;
    final ratio = (bestProgressOnPoly / polyTotalLength).clamp(0.0, 1.0);
    return ratio * nominalLengthMeters;
  }

  /// Interpolates a `(lat, lng, headingDeg)` pose along a polyline for a given
  /// normalized fraction `t` in `[0, 1]`.
  static ({double lat, double lng, double headingDeg}) interpolatePolyline(
    List<List<double>> polyline,
    double fraction,
  ) {
    final clamped = fraction.clamp(0.0, 1.0);
    if (polyline.length < 2) {
      return (lat: polyline.first[0], lng: polyline.first[1], headingDeg: 0.0);
    }

    final segLengths = <double>[];
    var total = 0.0;
    for (var i = 0; i < polyline.length - 1; i++) {
      final len = distanceMeters(
        polyline[i][0],
        polyline[i][1],
        polyline[i + 1][0],
        polyline[i + 1][1],
      );
      segLengths.add(len);
      total += len;
    }

    final targetDist = clamped * total;
    var acc = 0.0;
    for (var i = 0; i < segLengths.length; i++) {
      final nextAcc = acc + segLengths[i];
      if (targetDist <= nextAcc || i == segLengths.length - 1) {
        final localT = segLengths[i] > 0
            ? ((targetDist - acc) / segLengths[i]).clamp(0.0, 1.0)
            : 0.0;
        final lat =
            polyline[i][0] + (polyline[i + 1][0] - polyline[i][0]) * localT;
        final lng =
            polyline[i][1] + (polyline[i + 1][1] - polyline[i][1]) * localT;
        final heading = bearingDegrees(
          polyline[i][0],
          polyline[i][1],
          polyline[i + 1][0],
          polyline[i + 1][1],
        );
        return (lat: lat, lng: lng, headingDeg: heading);
      }
      acc = nextAcc;
    }

    final last = polyline.last;
    final prev = polyline[polyline.length - 2];
    return (
      lat: last[0],
      lng: last[1],
      headingDeg: bearingDegrees(prev[0], prev[1], last[0], last[1]),
    );
  }

  static double _toRad(double deg) => deg * math.pi / 180.0;
  static double _toDeg(double rad) => rad * 180.0 / math.pi;
}
