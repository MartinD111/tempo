part of 'section_engine.dart';

/// Decoder for the bundled directional road sections and measurement flags.
abstract final class SectionCatalog {
  static List<RoadSection> parse(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! Map<String, Object?> ||
        decoded['version'] != 1 ||
        decoded['sections'] is! List<Object?>) {
      throw const FormatException('Invalid section catalog envelope');
    }
    final rawSections = decoded['sections']! as List<Object?>;
    return List<RoadSection>.unmodifiable(
      rawSections.map(_decodeSection).toList(growable: false),
    );
  }

  static RoadSection _decodeSection(Object? raw) {
    if (raw case {
      'id': String id,
      'highway': String highway,
      'name': String name,
      'entryLabel': String entryLabel,
      'exitLabel': String exitLabel,
      'direction': String direction,
      'speedLimitKmh': num limit,
      'lengthMeters': num length,
      'hasTunnels': bool hasTunnels,
      'unambiguous': bool unambiguous,
      'measurementEnabled': bool measurementEnabled,
      'entry': [final a, final b],
      'exit': [final c, final d],
      'polyline': List<Object?> points,
    }) {
      return RoadSection(
        id: id,
        highway: highway,
        name: name,
        entryLabel: entryLabel,
        exitLabel: exitLabel,
        direction: direction,
        limitKmh: limit.toDouble(),
        lengthMeters: length.toDouble(),
        hasTunnels: hasTunnels,
        unambiguous: unambiguous,
        measurementEnabled: measurementEnabled,
        entry: Gate(_point(a), _point(b)),
        exit: Gate(_point(c), _point(d)),
        polyline: points.map(_point).toList(growable: false),
      );
    }
    throw const FormatException('Invalid section catalog entry');
  }

  static GeoPoint _point(Object? raw) {
    if (raw case [num lat, num lon]) {
      return GeoPoint(lat.toDouble(), lon.toDouble());
    }
    throw const FormatException('Expected [latitude, longitude]');
  }
}
