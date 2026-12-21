import 'package:flutter/foundation.dart';

/// A single directional Slovenian highway average-speed control section.
@immutable
class HighwaySection {
  const HighwaySection({
    required this.id,
    required this.highway,
    required this.name,
    required this.entryLabel,
    required this.exitLabel,
    required this.direction,
    required this.speedLimitKmh,
    required this.lengthMeters,
    required this.entryLat,
    required this.entryLng,
    required this.exitLat,
    required this.exitLng,
    required this.entryHeadingDeg,
    required this.triggerRadiusMeters,
    required this.hasTunnels,
    required this.waypoints,
  });

  final String id;
  final String highway;
  final String name;
  final String entryLabel;
  final String exitLabel;
  final String direction;
  final int speedLimitKmh;
  final int lengthMeters;
  final double entryLat;
  final double entryLng;
  final double exitLat;
  final double exitLng;
  final double entryHeadingDeg;
  final double triggerRadiusMeters;
  final bool hasTunnels;
  final List<List<double>> waypoints;

  double get lengthKm => lengthMeters / 1000.0;

  /// Arrow-formatted section route for active banner & summary sheet (e.g. `Trojane → Blagovica`).
  String get routeArrowName => '$entryLabel → $exitLabel';

  /// Effective polyline including entry and exit points.
  List<List<double>> get effectivePolyline => waypoints.length >= 2
      ? waypoints
      : <List<double>>[
          <double>[entryLat, entryLng],
          <double>[exitLat, exitLng],
        ];

  factory HighwaySection.fromJson(Map<String, dynamic> json) {
    final rawWaypoints = json['waypoints'] as List<dynamic>?;
    final parsedWaypoints = rawWaypoints == null
        ? <List<double>>[]
        : rawWaypoints
            .map((dynamic pt) {
              final coords = pt as List<dynamic>;
              return <double>[
                (coords[0] as num).toDouble(),
                (coords[1] as num).toDouble(),
              ];
            })
            .toList(growable: false);

    return HighwaySection(
      id: json['id'] as String,
      highway: json['highway'] as String,
      name: json['name'] as String,
      entryLabel: json['entryLabel'] as String,
      exitLabel: json['exitLabel'] as String,
      direction: json['direction'] as String,
      speedLimitKmh: (json['speedLimitKmh'] as num).toInt(),
      lengthMeters: (json['lengthMeters'] as num).toInt(),
      entryLat: (json['entryLat'] as num).toDouble(),
      entryLng: (json['entryLng'] as num).toDouble(),
      exitLat: (json['exitLat'] as num).toDouble(),
      exitLng: (json['exitLng'] as num).toDouble(),
      entryHeadingDeg: (json['entryHeadingDeg'] as num).toDouble(),
      triggerRadiusMeters: (json['triggerRadiusMeters'] as num).toDouble(),
      hasTunnels: (json['hasTunnels'] as bool?) ?? false,
      waypoints: parsedWaypoints,
    );
  }

  Map<String, dynamic> toCarMap() => <String, dynamic>{
        'id': id,
        'highway': highway,
        'name': name,
        'routeArrowName': routeArrowName,
        'direction': direction,
        'speedLimitKmh': speedLimitKmh,
        'lengthMeters': lengthMeters,
        'lengthKm': lengthKm,
        'hasTunnels': hasTunnels,
      };
}
