import 'package:flutter/foundation.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/pacing_calculator.dart';
import '../services/native_engine_bridge.dart';
import 'highway_section.dart';
import 'telemetry_fix.dart';

/// Core state machine phase for section-control tracking.
enum DrivePhase {
  standby,
  active,
  completed,
}

/// Summary frozen when exiting a section (also persisted to Drift SQLite).
@immutable
class CompletedSectionSummary {
  const CompletedSectionSummary({
    required this.section,
    required this.finalAverageSpeedKmh,
    required this.durationSeconds,
    required this.completedAt,
  });

  final HighwaySection section;
  final double finalAverageSpeedKmh;
  final int durationSeconds;
  final DateTime completedAt;

  int get roundedAvgKmh => finalAverageSpeedKmh.round();
  bool get isWithinLimit => roundedAvgKmh <= section.speedLimitKmh;
  SpeedStatus get status =>
      GlassThemeTokens.statusFor(finalAverageSpeedKmh, section.speedLimitKmh);
}

/// Complete immutable snapshot consumed by the Drive UI and pushed to Android Auto / CarPlay.
@immutable
class DriveState {
  const DriveState({
    required this.phase,
    required this.gpsState,
    required this.manualDriveActive,
    required this.permissionOutcome,
    required this.backgroundKillDetected,
    required this.currentSpeedKmh,
    required this.averageSpeedKmh,
    required this.activeSection,
    required this.entryTimestamp,
    required this.elapsedSeconds,
    required this.progressedMeters,
    required this.remainingMeters,
    required this.estimatedRemainingSeconds,
    required this.inTunnelDropout,
    required this.pacing,
    required this.nextSection,
    required this.distanceToNextMeters,
    required this.etaToNextSeconds,
    required this.completedSummary,
    required this.isDebugOverride,
    this.gpsErrorHint,
  });

  factory DriveState.initial({HighwaySection? defaultNextSection}) {
    return DriveState(
      phase: DrivePhase.standby,
      gpsState: GpsSignalState.disabled,
      manualDriveActive: false,
      permissionOutcome: GpsPermissionOutcome.denied,
      backgroundKillDetected: false,
      currentSpeedKmh: 0,
      averageSpeedKmh: 0,
      activeSection: null,
      entryTimestamp: null,
      elapsedSeconds: 0,
      progressedMeters: 0,
      remainingMeters: 0,
      estimatedRemainingSeconds: 0,
      inTunnelDropout: false,
      pacing: null,
      nextSection: defaultNextSection,
      distanceToNextMeters: null,
      etaToNextSeconds: null,
      completedSummary: null,
      isDebugOverride: false,
    );
  }

  final DrivePhase phase;
  final GpsSignalState gpsState;
  final bool manualDriveActive;
  final GpsPermissionOutcome permissionOutcome;
  final bool backgroundKillDetected;
  final double currentSpeedKmh;
  final double averageSpeedKmh;
  final HighwaySection? activeSection;
  final DateTime? entryTimestamp;
  final double elapsedSeconds;
  final double progressedMeters;
  final double remainingMeters;
  final int estimatedRemainingSeconds;
  final bool inTunnelDropout;
  final PacingGuidance? pacing;
  final HighwaySection? nextSection;
  final double? distanceToNextMeters;
  final int? etaToNextSeconds;
  final CompletedSectionSummary? completedSummary;
  final bool isDebugOverride;
  final String? gpsErrorHint;

  bool get isStandby => phase == DrivePhase.standby;
  bool get isActive => phase == DrivePhase.active || phase == DrivePhase.completed;
  bool get isCompleted => phase == DrivePhase.completed;

  double get progressFraction {
    final sec = activeSection;
    if (sec == null || sec.lengthMeters <= 0) return 0.0;
    return (progressedMeters / sec.lengthMeters).clamp(0.0, 1.0);
  }

  SpeedStatus get semanticStatus {
    if (phase == DrivePhase.standby) return SpeedStatus.idle;
    final sec = activeSection ?? completedSummary?.section;
    if (sec == null) return SpeedStatus.idle;
    final avg = phase == DrivePhase.completed && completedSummary != null
        ? completedSummary!.finalAverageSpeedKmh
        : averageSpeedKmh;
    return GlassThemeTokens.statusFor(avg, sec.speedLimitKmh);
  }

  double get ringFraction {
    if (phase == DrivePhase.standby) {
      return (currentSpeedKmh / 160.0).clamp(0.002, 1.0);
    }
    final sec = activeSection ?? completedSummary?.section;
    final limit = sec?.speedLimitKmh ?? 100;
    final avg = phase == DrivePhase.completed && completedSummary != null
        ? completedSummary!.finalAverageSpeedKmh
        : averageSpeedKmh;
    return (avg / (limit * 1.3)).clamp(0.002, 1.0);
  }

  DriveState copyWith({
    DrivePhase? phase,
    GpsSignalState? gpsState,
    bool? manualDriveActive,
    GpsPermissionOutcome? permissionOutcome,
    bool? backgroundKillDetected,
    double? currentSpeedKmh,
    double? averageSpeedKmh,
    HighwaySection? activeSection,
    bool clearActiveSection = false,
    DateTime? entryTimestamp,
    bool clearEntryTimestamp = false,
    double? elapsedSeconds,
    double? progressedMeters,
    double? remainingMeters,
    int? estimatedRemainingSeconds,
    bool? inTunnelDropout,
    PacingGuidance? pacing,
    bool clearPacing = false,
    HighwaySection? nextSection,
    bool clearNextSection = false,
    double? distanceToNextMeters,
    bool clearDistanceToNext = false,
    int? etaToNextSeconds,
    bool clearEtaToNext = false,
    CompletedSectionSummary? completedSummary,
    bool clearCompletedSummary = false,
    bool? isDebugOverride,
    String? gpsErrorHint,
    bool clearGpsErrorHint = false,
  }) {
    return DriveState(
      phase: phase ?? this.phase,
      gpsState: gpsState ?? this.gpsState,
      manualDriveActive: manualDriveActive ?? this.manualDriveActive,
      permissionOutcome: permissionOutcome ?? this.permissionOutcome,
      backgroundKillDetected:
          backgroundKillDetected ?? this.backgroundKillDetected,
      currentSpeedKmh: currentSpeedKmh ?? this.currentSpeedKmh,
      averageSpeedKmh: averageSpeedKmh ?? this.averageSpeedKmh,
      activeSection:
          clearActiveSection ? null : (activeSection ?? this.activeSection),
      entryTimestamp: clearEntryTimestamp
          ? null
          : (entryTimestamp ?? this.entryTimestamp),
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      progressedMeters: progressedMeters ?? this.progressedMeters,
      remainingMeters: remainingMeters ?? this.remainingMeters,
      estimatedRemainingSeconds:
          estimatedRemainingSeconds ?? this.estimatedRemainingSeconds,
      inTunnelDropout: inTunnelDropout ?? this.inTunnelDropout,
      pacing: clearPacing ? null : (pacing ?? this.pacing),
      nextSection: clearNextSection ? null : (nextSection ?? this.nextSection),
      distanceToNextMeters: clearDistanceToNext
          ? null
          : (distanceToNextMeters ?? this.distanceToNextMeters),
      etaToNextSeconds:
          clearEtaToNext ? null : (etaToNextSeconds ?? this.etaToNextSeconds),
      completedSummary: clearCompletedSummary
          ? null
          : (completedSummary ?? this.completedSummary),
      isDebugOverride: isDebugOverride ?? this.isDebugOverride,
      gpsErrorHint:
          clearGpsErrorHint ? null : (gpsErrorHint ?? this.gpsErrorHint),
    );
  }
}
