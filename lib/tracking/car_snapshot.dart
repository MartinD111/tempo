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
    this.averageOver,
    this.alerts = false,
  });

  /// Mirrors what the phone shows for the same reading.
  factory CarSnapshot.from(
    SectionReading reading, {
    required double? tripAverageKmh,
    required double? currentKmh,
    required bool sl,
    required bool alerts,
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
    final averageOver = _averageOver(reading);
    final average = reading.averageKmh ?? tripAverageKmh;
    final remaining = reading.remainingMeters;
    return CarSnapshot(
      phase: phase,
      status: averageOver ?? false
          ? (sl ? 'Povprečje nad omejitvijo' : 'Average over the limit')
          : _status(reading.phase, phase, sl),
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
      averageOver: averageOver,
      alerts: alerts,
    );
  }

  static bool? _averageOver(SectionReading reading) {
    final average = reading.averageKmh, limit = reading.limitKmh;
    if (average == null ||
        limit == null ||
        reading.phase == SectionPhase.completed) {
      return null;
    }
    final shown = roundKmh(average);
    return shown == limit ? null : shown > limit;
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

  /// True above the limit and false below it, for the average of a section
  /// being measured. Null exactly at the limit or without such an average, so
  /// neither a lost signal nor a speed at the limit counts as a change.
  final bool? averageOver;

  /// Whether the driver wants to be alerted.
  final bool alerts;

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
    averageOver: averageOver,
    alerts: alerts,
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
    'averageOver': averageOver,
    'alerts': alerts,
  };

  @override
  bool operator ==(Object other) =>
      other is CarSnapshot && mapEquals(toMap(), other.toMap());

  @override
  int get hashCode => Object.hashAll(toMap().values);
}
