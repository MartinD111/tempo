import 'package:flutter/services.dart';

import '../../core/utils/slovenian_formatters.dart';
import '../models/drive_state.dart';
import '../models/highway_section.dart';
import '../models/telemetry_fix.dart';

/// Platform bridge pushing live drive telemetry & section lists to
/// Android Auto (Jetpack Car App Library) and Apple CarPlay (`CarPlay` templates).
///
/// Fails silently when running on non-automotive environments or unit tests.
class CarDisplayBridge {
  static const MethodChannel _channel = MethodChannel(
    'si.sekcijsko.app/car_bridge',
  );

  String? _lastSignature;

  /// Pushes the bundled Slovenian highway section catalog to CarPlay & Android Auto.
  Future<void> syncSections(List<HighwaySection> sections) async {
    try {
      await _channel.invokeMethod<void>(
        'updateSections',
        <String, dynamic>{
          'sections': sections.map((s) => s.toCarMap()).toList(growable: false),
        },
      );
    } on MissingPluginException {
      // Safe no-op in tests or unsupported desktop shells.
    } on PlatformException {
      // Keep core telemetry unaffected if head unit disconnects mid-call.
    }
  }

  /// Pushes the current [DriveState] snapshot to connected Android Auto / Apple CarPlay screens.
  Future<void> publishDriveState(DriveState state) async {
    final payload = buildPayload(state);
    final signature = payload.toString();
    if (signature == _lastSignature) return;
    _lastSignature = signature;

    try {
      await _channel.invokeMethod<void>('updateTelemetry', payload);
    } on MissingPluginException {
      // Safe no-op in tests or unsupported desktop shells.
    } on PlatformException {
      // Ignore transient head-unit detach errors.
    }
  }

  /// Builds the structured Slovenian automotive telemetry payload shared by
  /// both Android Auto `DriveCarScreen` and Apple CarPlay `CarPlaySceneDelegate`.
  static Map<String, dynamic> buildPayload(DriveState state) {
    final activeSec = state.activeSection ?? state.completedSummary?.section;
    final nextSec = state.nextSection;
    final pacing = state.pacing;

    String pacingLabel;
    if (state.inTunnelDropout) {
      pacingLabel = 'Tunel · čakam GPS (merjenje časa teče)';
    } else if (state.isCompleted && state.completedSummary != null) {
      pacingLabel = state.completedSummary!.isWithinLimit
          ? 'V okviru omejitve'
          : 'Prekoračitev';
    } else if (pacing != null) {
      if (pacing.isOverLimit) {
        pacingLabel = pacing.isRecoverable
            ? 'Za varno povprečje vozi ${pacing.targetSpeedKmh} km/h'
            : 'Prekoračitev neizogibna · zmanjšaj hitrost';
      } else {
        pacingLabel = 'V varnem območju · +${pacing.reserveKmh} km/h rezerve';
      }
    } else {
      pacingLabel = 'Pripravljenost · ni aktivnega odseka';
    }

    String gpsLabel;
    switch (state.gpsState) {
      case GpsSignalState.locked:
        gpsLabel = 'GPS zaklenjen';
      case GpsSignalState.searching:
        gpsLabel = 'Iščem GPS...';
      case GpsSignalState.tunnel:
        gpsLabel = 'Tunel · čakam GPS...';
      case GpsSignalState.disabled:
        gpsLabel = 'GPS izklopljen';
      case GpsSignalState.simulated:
        gpsLabel = 'GPS simulacija';
    }

    final remainingKmText =
        'Še ${SlovenianFormatters.metersToKm1(state.remainingMeters)} km';
    final remainingTimeText =
        SlovenianFormatters.durationMinSec(state.estimatedRemainingSeconds);
    final approachText = state.distanceToNextMeters != null
        ? 'čez ${SlovenianFormatters.metersToKm1(state.distanceToNextMeters!)} km'
        : '';

    return <String, dynamic>{
      'phase': state.phase.name,
      'status': state.semanticStatus.name,
      'gpsState': state.gpsState.name,
      'gpsLabel': gpsLabel,
      'inTunnel': state.inTunnelDropout,
      'currentSpeedKmh': state.currentSpeedKmh.round(),
      'averageSpeedKmh': state.isCompleted && state.completedSummary != null
          ? state.completedSummary!.roundedAvgKmh
          : state.averageSpeedKmh.round(),
      'sectionHighway': activeSec?.highway ?? nextSec?.highway ?? '',
      'sectionName': activeSec?.routeArrowName ?? nextSec?.name ?? '',
      'sectionLengthKm': activeSec != null
          ? '${SlovenianFormatters.km1(activeSec.lengthKm)} km'
          : '',
      'speedLimitKmh': activeSec?.speedLimitKmh ?? nextSec?.speedLimitKmh ?? 0,
      'pacingLabel': pacingLabel,
      'remainingKmText': remainingKmText,
      'remainingTimeText': remainingTimeText,
      'progressPercent': (state.progressFraction * 100).round(),
      'approachText': approachText,
      'isOverLimit': pacing?.isOverLimit ?? false,
    };
  }
}
