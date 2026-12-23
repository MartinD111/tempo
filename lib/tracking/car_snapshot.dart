import 'package:flutter/foundation.dart';

import '../core/utils/slovenian_formatters.dart';
import '../domain/section_engine.dart';

enum CarPhase { waiting, approaching, measuring, over, completed, noSignal }

/// What a car display shows. Unknown values stay null and are never zero.
@immutable
final class CarSnapshot {
  const CarSnapshot({
    required this.phase,
    required this.status,
    required this.language,
    this.sectionName,
    this.limitKmh,
    this.averageKmh,
    this.sectionAverage = false,
    this.currentKmh,
    this.remainingMeters,
    this.overLimit = false,
  });

  /// Mirrors what the phone shows for the same reading.
  factory CarSnapshot.from(
    SectionReading reading, {
    required double? tripAverageKmh,
    required double? currentKmh,
    required bool sl,
  }) {
    final limit = reading.limitKmh;
    final over =
        reading.phase == SectionPhase.warning ||
        (limit != null &&
            (roundKmh(reading.averageKmh ?? 0) > limit ||
                (reading.phase != SectionPhase.completed &&
                    roundKmh(reading.currentKmh ?? 0) > limit)));
    final phase = switch (reading.phase) {
      SectionPhase.idle when reading.currentKmh == null => CarPhase.noSignal,
      SectionPhase.idle || SectionPhase.missedEntry => CarPhase.waiting,
      SectionPhase.approaching => CarPhase.approaching,
      SectionPhase.measuring ||
      SectionPhase.warning => over ? CarPhase.over : CarPhase.measuring,
      SectionPhase.completed => CarPhase.completed,
      SectionPhase.degraded => CarPhase.noSignal,
    };
    final average = reading.averageKmh ?? tripAverageKmh;
    final remaining = reading.remainingMeters;
    return CarSnapshot(
      phase: phase,
      status: _status(reading.phase, phase, sl),
      language: sl ? 'sl' : 'en',
      sectionName: reading.sectionName,
      limitKmh: limit?.round(),
      averageKmh: average == null ? null : roundKmh(average),
      sectionAverage: reading.averageKmh != null,
      currentKmh: currentKmh == null ? null : roundKmh(currentKmh),
      remainingMeters: remaining == null || phase == CarPhase.completed
          ? null
          : (remaining / _remainingStep).round() * _remainingStep,
      overLimit: over,
    );
  }

  static const _remainingStep = 100;

  final CarPhase phase;

  /// A short sentence for [phase], already in [language].
  final String status;
  final String language;
  final String? sectionName;
  final int? limitKmh;
  final int? averageKmh;

  /// False when [averageKmh] is the average of the whole drive.
  final bool sectionAverage;
  final int? currentKmh;
  final int? remainingMeters;
  final bool overLimit;

  String? get remaining {
    final meters = remainingMeters;
    if (meters == null) return null;
    final km = SlovenianFormatters.metersToKm1(meters.toDouble());
    return '${language == 'sl' ? km : km.replaceAll(',', '.')} km';
  }

  /// The same result with a newer current speed.
  CarSnapshot withCurrent(int? kmh) => CarSnapshot(
    phase: phase,
    status: status,
    language: language,
    sectionName: sectionName,
    limitKmh: limitKmh,
    averageKmh: averageKmh,
    sectionAverage: sectionAverage,
    currentKmh: kmh,
    remainingMeters: remainingMeters,
    overLimit: overLimit,
  );

  static String _status(
    SectionPhase reading,
    CarPhase phase,
    bool sl,
  ) => switch ((phase, reading)) {
    (CarPhase.noSignal, SectionPhase.idle) =>
      sl ? 'Iskanje signala GPS' : 'Acquiring GPS',
    (CarPhase.noSignal, _) => sl ? 'Nezanesljiv signal GPS' : 'GPS unreliable',
    (CarPhase.waiting, SectionPhase.missedEntry) =>
      sl ? 'Začetka nismo zaznali' : 'Entry missed',
    (CarPhase.waiting, _) => sl ? 'Čakanje na odsek' : 'Waiting for a section',
    (CarPhase.approaching, _) =>
      sl ? 'Približevanje odseku' : 'Approaching section',
    (CarPhase.measuring, _) => sl ? 'Merjenje poteka' : 'Measuring',
    (CarPhase.over, _) => sl ? 'Presežena omejitev' : 'Over the limit',
    (CarPhase.completed, _) => sl ? 'Konec odseka' : 'Section complete',
  };

  Map<String, Object?> toMap() => {
    'phase': phase.name,
    'status': status,
    'language': language,
    'sectionName': sectionName,
    'limitKmh': limitKmh,
    'averageKmh': averageKmh,
    'sectionAverage': sectionAverage,
    'currentKmh': currentKmh,
    'remainingMeters': remainingMeters,
    'remaining': remaining,
    'overLimit': overLimit,
  };

  @override
  bool operator ==(Object other) =>
      other is CarSnapshot && mapEquals(toMap(), other.toMap());

  @override
  int get hashCode => Object.hashAll(toMap().values);
}
