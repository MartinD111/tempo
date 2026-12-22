part of 'section_engine.dart';

/// Decoder for the bundled fixture only. GPX waypoints target Xcode, and the
/// matching track targets Android. Never accepts production route data.
final class DemoRoute {
  DemoRoute._(RoadSection section, List<PositionFix> samples)
    : sections = List.unmodifiable([section]),
      fixes = List.unmodifiable(samples);

  final List<RoadSection> sections;
  final List<PositionFix> fixes;

  factory DemoRoute.parse(String json, String gpx) {
    if (jsonDecode(json) case {
      'version': 1,
      'fictional': true,
      'id': String id,
      'polyline': List<Object?> points,
      'entry': [final a, final b],
      'exit': [final c, final d],
      'lengthMeters': num length,
      'limitKmh': num? limit,
      'unambiguous': bool closed,
    }) {
      final section = RoadSection(
        id: id,
        polyline: points.map(_point).toList(),
        entry: Gate(_point(a), _point(b)),
        exit: Gate(_point(c), _point(d)),
        lengthMeters: length.toDouble(),
        limitKmh: limit?.toDouble(),
        unambiguous: closed,
        name: 'Demo vožnja',
        highway: 'DEMO',
        entryLabel: 'Start',
        exitLabel: 'Cilj',
      );
      return DemoRoute._(section, _samples(section, gpx));
    }
    throw const FormatException('Expected a fictional route');
  }

  static GeoPoint _point(Object? raw) {
    if (raw case [num lat, num lon]) {
      return GeoPoint(lat.toDouble(), lon.toDouble());
    }
    throw const FormatException('Expected [latitude, longitude]');
  }

  static List<PositionFix> _samples(RoadSection section, String gpx) {
    final waypoints = RegExp(
      r'<wpt lat="([-.0-9]+)" lon="([-.0-9]+)"><time>([^<]+Z)</time></wpt>',
    );
    final points = waypoints
        .allMatches(gpx)
        .map(
          (match) => (
            location: GeoPoint(
              double.parse(match[1]!),
              double.parse(match[2]!),
            ),
            time: DateTime.parse(match[3]!).millisecondsSinceEpoch,
          ),
        )
        .toList();
    if (points.length < 2 || points.length != '<wpt '.allMatches(gpx).length) {
      throw const FormatException('Incomplete demo GPX');
    }
    final fixes = <PositionFix>[];
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final next = points[math.max(1, i)];
      final last = points[math.max(0, i - 1)];
      final dt = next.time - last.time;
      if (dt <= 0 || !point.location._valid) {
        throw const FormatException('Invalid GPX fix');
      }
      final v = section._xy(next.location) - section._xy(last.location);
      fixes.add(
        PositionFix(
          latitude: point.location.latitude,
          longitude: point.location.longitude,
          accuracyMeters: 3,
          headingDeg: (math.atan2(v.x, v.y) * 180 / math.pi + 360) % 360,
          speedMps: v.length * 1000 / dt,
          timestampMs: point.time,
          receivedMs: point.time + 50,
          monotonicMs: point.time - points.first.time,
        ),
      );
    }
    return fixes;
  }
}
