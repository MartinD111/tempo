import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/geo_math.dart';
import '../../../core/utils/pacing_calculator.dart';
import '../../../data/models/drive_state.dart';
import '../../../data/models/highway_section.dart';
import '../../../data/models/telemetry_fix.dart';
import '../../../data/services/native_engine_bridge.dart';

/// Instant preset states accessible via Demo / Field Diagnostics.
enum DebugPreset {
  standby,
  activeSafe,
  activeOver,
  completed,
}

/// Core Phase 1 Section-Control State Machine:
/// - Manual Mode lifecycle (uses native iOS CoreLocation / Android ForegroundService
///   requiring ONLY "When In Use" permission)
/// - Never triggers OS permission dialogs before Prominent Disclosure acceptance
/// - Direction-aware entry/exit geofencing (±45°)
/// - Tunnel GPS dropout resilience (average speed = official section length ÷ elapsed time)
/// - Slovenian Voice Alerts with transient Audio Ducking (does not break Google Maps)
/// - Release-safe FieldLogger audit trail + CarPlay/Android Auto bridge sync
class DriveController extends Notifier<DriveState> {
  static const double _speedSmoothingAlpha = 0.45;
  static const double _tunnelDropoutThresholdSec = 3.5;
  static const double _minTriggerSpeedKmh = 15.0;
  static const Duration _completedSheetAutoDismiss = Duration(seconds: 7);
  static const Duration _voiceAlertCooldown = Duration(seconds: 25);

  List<HighwaySection> _sections = const <HighwaySection>[];
  StreamSubscription<TelemetryFix>? _gpsSubscription;
  Timer? _heartbeatTimer;
  Timer? _autoDismissTimer;
  DateTime? _lastFixReceivedAt;
  DateTime? _lastOverSpeedVoiceAt;
  double _smoothedSpeedKmh = 0.0;
  bool _isSimulationRunning = false;
  double _simSpeedKmh = 112.0;

  bool get isSimulationRunning => _isSimulationRunning;
  double get simulationSpeedKmh => _simSpeedKmh;

  @override
  DriveState build() {
    ref.onDispose(_disposeResources);
    _bootstrap();
    return DriveState.initial();
  }

  Future<void> _bootstrap() async {
    final logger = ref.read(fieldLoggerProvider);
    try {
      _sections = await ref.read(sectionRepositoryProvider).loadSections();
      if (!ref.mounted) return;
      final defaultNext = _sections.isNotEmpty ? _sections.first : null;
      final bgKill =
          await ref.read(preferencesServiceProvider).loadBackgroundKillDetected();
      if (!ref.mounted) return;

      // Passive permission check ONLY (never pops an OS dialog before disclosure!).
      final perm = await ref.read(nativeEngineBridgeProvider).checkPermission();
      if (!ref.mounted) return;

      state = state.copyWith(
        nextSection: defaultNext,
        permissionOutcome: perm,
        backgroundKillDetected: bgKill,
      );
      logger.log(
        'BOOT',
        'Loaded ${_sections.length} SI sections | perm=${perm.name}',
      );
      unawaited(ref.read(carDisplayBridgeProvider).syncSections(_sections));
      _startHeartbeat();
    } catch (e) {
      logger.log('BOOT_ERR', '$e');
    }
  }

  /// Called on app resume to detect whether Samsung/Xiaomi killed the native
  /// ForegroundService while Manual Mode was supposedly active.
  Future<void> checkBackgroundHealthOnResume() async {
    if (!state.manualDriveActive || state.isDebugOverride) return;
    final bridge = ref.read(nativeEngineBridgeProvider);
    final running = await bridge.isManualDriveRunning();
    if (!ref.mounted) return;
    if (!running) {
      ref.read(fieldLoggerProvider).log(
            'BG_WATCHDOG',
            'Native service stopped unexpectedly in background — showing battery hint',
          );
      await ref
          .read(preferencesServiceProvider)
          .saveBackgroundKillDetected(true);
      if (!ref.mounted) return;
      state = state.copyWith(
        manualDriveActive: false,
        backgroundKillDetected: true,
        gpsState: GpsSignalState.disabled,
        gpsErrorHint: 'Sistem je ustavil ozadje · preveri nastavitve baterije',
      );
      _publishToCar();
    }
  }

  /// Requests location permission AFTER Prominent Disclosure acceptance and starts Manual Mode.
  Future<bool> acceptDisclosureAndStartDrive() async {
    await ref.read(disclosureAcceptedProvider.notifier).markAccepted();
    return startManualDrive(requestIfNeeded: true);
  }

  /// Starts Phase 1 Manual Mode driving using the native Swift/Kotlin engine.
  Future<bool> startManualDrive({bool requestIfNeeded = true}) async {
    final logger = ref.read(fieldLoggerProvider);
    final bridge = ref.read(nativeEngineBridgeProvider);

    _stopSimulationInternal();
    _gpsSubscription?.cancel();
    _gpsSubscription = null;

    var outcome = await bridge.checkPermission();
    if (outcome == GpsPermissionOutcome.denied && requestIfNeeded) {
      logger.log('PERMISSION', 'Requesting When-In-Use / Fine location');
      outcome = await bridge.requestPermission();
    }
    if (!ref.mounted) return false;

    logger.log('PERMISSION', 'Outcome=${outcome.name}');

    if (outcome != GpsPermissionOutcome.granted) {
      final hint = switch (outcome) {
        GpsPermissionOutcome.serviceDisabled =>
          'Lokacijske storitve (GPS) so izklopljene',
        GpsPermissionOutcome.denied => 'Dovoljenje za lokacijo ni odobreno',
        GpsPermissionOutcome.deniedForever =>
          'Omogoči natančno lokacijo v nastavitvah naprave',
        GpsPermissionOutcome.granted => null,
      };
      state = state.copyWith(
        manualDriveActive: false,
        permissionOutcome: outcome,
        gpsState: GpsSignalState.disabled,
        gpsErrorHint: hint,
        isDebugOverride: false,
      );
      _publishToCar();
      return false;
    }

    final started = await bridge.startManualDrive();
    if (!ref.mounted) return false;

    if (!started) {
      logger.log('NATIVE_ERR', 'startManualDrive returned false');
      state = state.copyWith(
        manualDriveActive: false,
        permissionOutcome: outcome,
        gpsState: GpsSignalState.disabled,
        gpsErrorHint: 'Zagon GPS sledenja ni uspel',
      );
      return false;
    }

    await ref
        .read(preferencesServiceProvider)
        .saveBackgroundKillDetected(false);
    if (!ref.mounted) return false;

    logger.log('MANUAL_START', 'Native engine active (When-In-Use / Foreground)');
    state = state.copyWith(
      manualDriveActive: true,
      permissionOutcome: outcome,
      backgroundKillDetected: false,
      isDebugOverride: false,
      gpsState: GpsSignalState.searching,
      clearGpsErrorHint: true,
    );

    _gpsSubscription = bridge.locationStream().listen(
      processFix,
      onError: (Object err) {
        logger.log('GPS_ERR', '$err');
        if (!ref.mounted) return;
        state = state.copyWith(
          gpsState: state.phase == DrivePhase.active
              ? GpsSignalState.tunnel
              : GpsSignalState.searching,
          inTunnelDropout: state.phase == DrivePhase.active,
        );
        _publishToCar();
      },
    );
    _publishToCar();
    return true;
  }

  /// Cleanly stops Manual Mode driving and releases native GPS hardware.
  Future<void> stopManualDrive() async {
    _stopSimulationInternal();
    _gpsSubscription?.cancel();
    _gpsSubscription = null;
    _autoDismissTimer?.cancel();
    await ref.read(nativeEngineBridgeProvider).stopManualDrive();
    if (!ref.mounted) return;

    ref.read(fieldLoggerProvider).log('MANUAL_STOP', 'User stopped manual drive');
    _smoothedSpeedKmh = 0.0;
    state = state.copyWith(
      phase: DrivePhase.standby,
      manualDriveActive: false,
      gpsState: GpsSignalState.disabled,
      currentSpeedKmh: 0,
      averageSpeedKmh: 0,
      clearActiveSection: true,
      clearEntryTimestamp: true,
      elapsedSeconds: 0,
      progressedMeters: 0,
      remainingMeters: 0,
      estimatedRemainingSeconds: 0,
      inTunnelDropout: false,
      clearPacing: true,
      clearCompletedSummary: true,
      isDebugOverride: false,
      clearGpsErrorHint: true,
    );
    _publishToCar();
  }

  /// Tests native sound notification chime + Audio Ducking (for Settings / Google Maps test).
  Future<bool> testVoiceDuckingAlert() async {
    const msg = 'TEMPO preizkus zvočnega opozorila.';
    ref.read(fieldLoggerProvider).log('AUDIO_DUCK', 'Manual sound alert test');
    return ref
        .read(nativeEngineBridgeProvider)
        .speakAlert(msg, timeSensitive: true, kind: 'test');
  }

  /// Public telemetry ingestion entry point (also directly unit-testable).
  void processFix(TelemetryFix fix) {
    if (!ref.mounted) return;
    if (state.isDebugOverride && !fix.isSimulated) return;

    final wasInTunnel = state.inTunnelDropout;
    _lastFixReceivedAt = fix.timestamp;

    final rawKmh = fix.speedKmh;
    if (rawKmh < 1.5) {
      _smoothedSpeedKmh = 0.0;
    } else if (_smoothedSpeedKmh <= 0.1) {
      _smoothedSpeedKmh = rawKmh;
    } else {
      _smoothedSpeedKmh = _speedSmoothingAlpha * rawKmh +
          (1.0 - _speedSmoothingAlpha) * _smoothedSpeedKmh;
    }

    if (wasInTunnel) {
      ref.read(fieldLoggerProvider).log(
            'GPS_RECOVER',
            'Signal back after tunnel | acc=${fix.accuracyMeters.toStringAsFixed(0)}m spd=${_smoothedSpeedKmh.round()}km/h',
          );
    }

    final liveGpsState =
        fix.isSimulated ? GpsSignalState.simulated : GpsSignalState.locked;

    if (state.phase == DrivePhase.completed) {
      state = state.copyWith(
        gpsState: liveGpsState,
        currentSpeedKmh: _smoothedSpeedKmh,
      );
      return;
    }

    if (state.phase == DrivePhase.standby) {
      _handleStandbyFix(fix, liveGpsState);
    } else if (state.phase == DrivePhase.active) {
      _handleActiveFix(fix, liveGpsState);
    }

    _publishToCar();
  }

  void _handleStandbyFix(TelemetryFix fix, GpsSignalState gpsState) {
    HighwaySection? matchedEntry;
    HighwaySection? nearestUpcoming;
    double nearestDist = double.infinity;

    for (final section in _sections) {
      final distToEntry = GeoMath.distanceMeters(
        fix.latitude,
        fix.longitude,
        section.entryLat,
        section.entryLng,
      );

      final headingAligned = GeoMath.isHeadingAligned(
        fix.headingDeg,
        section.entryHeadingDeg,
      );

      if (distToEntry <= section.triggerRadiusMeters &&
          headingAligned &&
          _smoothedSpeedKmh >= _minTriggerSpeedKmh) {
        matchedEntry = section;
        break;
      }

      final bearingToEntry = GeoMath.bearingDegrees(
        fix.latitude,
        fix.longitude,
        section.entryLat,
        section.entryLng,
      );
      final approaching = fix.headingDeg < 0 ||
          GeoMath.isHeadingAligned(
            fix.headingDeg,
            bearingToEntry,
            toleranceDeg: 65.0,
          );
      final weightedDist = approaching ? distToEntry : distToEntry + 50000.0;

      if (weightedDist < nearestDist) {
        nearestDist = weightedDist;
        nearestUpcoming = section;
      }
    }

    if (matchedEntry != null) {
      final totalLen = matchedEntry.lengthMeters.toDouble();
      final initialAvg = _smoothedSpeedKmh;
      final pacing = PacingCalculator.calculate(
        totalLengthMeters: totalLen,
        speedLimitKmh: matchedEntry.speedLimitKmh,
        elapsedSeconds: 0.0,
        remainingMeters: totalLen,
        currentAverageKmh: initialAvg,
      );
      final speedMps = math.max(_smoothedSpeedKmh / 3.6, 1.0);
      _lastOverSpeedVoiceAt = null;

      ref.read(fieldLoggerProvider).log(
            'ENTER',
            '${matchedEntry.highway} ${matchedEntry.routeArrowName} | hdg=${fix.headingDeg.toStringAsFixed(0)}° (target ${matchedEntry.entryHeadingDeg.toStringAsFixed(0)}°) acc=${fix.accuracyMeters.toStringAsFixed(0)}m',
          );
      _speakIfEnabled(
        'Začetek sekcijskega merjenja ${matchedEntry.name}. Omejitev ${matchedEntry.speedLimitKmh} kilometrov na uro.',
        timeSensitive: true,
        kind: 'enter',
      );

      state = state.copyWith(
        phase: DrivePhase.active,
        gpsState: gpsState,
        currentSpeedKmh: _smoothedSpeedKmh,
        averageSpeedKmh: initialAvg,
        activeSection: matchedEntry,
        entryTimestamp: fix.timestamp,
        elapsedSeconds: 0.0,
        progressedMeters: 0.0,
        remainingMeters: totalLen,
        estimatedRemainingSeconds: (totalLen / speedMps).round(),
        inTunnelDropout: false,
        pacing: pacing,
        clearCompletedSummary: true,
      );
      return;
    }

    final realDistToNearest = nearestUpcoming != null
        ? GeoMath.distanceMeters(
            fix.latitude,
            fix.longitude,
            nearestUpcoming.entryLat,
            nearestUpcoming.entryLng,
          )
        : null;
    final etaSec = realDistToNearest != null && _smoothedSpeedKmh >= 10.0
        ? (realDistToNearest / (_smoothedSpeedKmh / 3.6)).round()
        : null;

    state = state.copyWith(
      gpsState: gpsState,
      currentSpeedKmh: _smoothedSpeedKmh,
      nextSection: nearestUpcoming ?? state.nextSection,
      distanceToNextMeters: realDistToNearest,
      clearDistanceToNext: realDistToNearest == null,
      etaToNextSeconds: etaSec,
      clearEtaToNext: etaSec == null,
      inTunnelDropout: false,
    );
  }

  void _handleActiveFix(TelemetryFix fix, GpsSignalState gpsState) {
    final section = state.activeSection;
    final entryTs = state.entryTimestamp;
    if (section == null || entryTs == null) return;

    final totalLen = section.lengthMeters.toDouble();
    final elapsedSec = math.max(
      1.0,
      fix.timestamp.difference(entryTs).inMilliseconds / 1000.0,
    );

    // Distance progressed strictly projected onto known highway polyline (never summing GPS jumps).
    final projectedMeters = GeoMath.progressAlongPolylineMeters(
      fix.latitude,
      fix.longitude,
      section.effectivePolyline,
      totalLen,
    );
    final progressed = math.max(state.progressedMeters, projectedMeters);
    final remaining = (totalLen - progressed).clamp(0.0, totalLen);

    final distToExit = GeoMath.distanceMeters(
      fix.latitude,
      fix.longitude,
      section.exitLat,
      section.exitLng,
    );

    final reachedExit = progressed >= totalLen - 35.0 ||
        (progressed >= totalLen * 0.72 &&
            distToExit <= section.triggerRadiusMeters);

    if (reachedExit) {
      // Exact official formula: section length ÷ total elapsed time from entry portal.
      final finalAvgKmh = (totalLen / elapsedSec) * 3.6;
      unawaited(
        _completeActiveSection(
          section: section,
          finalAverageSpeedKmh: finalAvgKmh,
          durationSeconds: elapsedSec.round(),
          completedAt: fix.timestamp,
        ),
      );
      return;
    }

    final rawAvgKmh =
        progressed >= 45.0 ? (progressed / elapsedSec) * 3.6 : _smoothedSpeedKmh;
    final avgKmh = elapsedSec < 3.0
        ? (rawAvgKmh * 0.5 + _smoothedSpeedKmh * 0.5)
        : rawAvgKmh;

    final pacing = PacingCalculator.calculate(
      totalLengthMeters: totalLen,
      speedLimitKmh: section.speedLimitKmh,
      elapsedSeconds: elapsedSec,
      remainingMeters: remaining,
      currentAverageKmh: avgKmh,
    );

    // Spoken audio-ducking guidance when over limit (throttled every 25s).
    if (avgKmh > section.speedLimitKmh + 2.0) {
      final now = fix.timestamp;
      final canSpeak = _lastOverSpeedVoiceAt == null ||
          now.difference(_lastOverSpeedVoiceAt!) >= _voiceAlertCooldown;
      if (canSpeak) {
        _lastOverSpeedVoiceAt = now;
        final speech = pacing.isRecoverable
            ? 'Povprečna hitrost je previsoka. Za varno povprečje vozi ${pacing.targetSpeedKmh} kilometrov na uro.'
            : 'Povprečna hitrost je previsoka. Zmanjšaj hitrost.';
        _speakIfEnabled(speech, timeSensitive: true, kind: 'warning');
      }
    }

    final effectiveSpeedMps = math.max(_smoothedSpeedKmh / 3.6, 5.0);
    final remSecs = (remaining / effectiveSpeedMps).round();

    state = state.copyWith(
      gpsState: gpsState,
      currentSpeedKmh: _smoothedSpeedKmh,
      averageSpeedKmh: avgKmh,
      elapsedSeconds: elapsedSec,
      progressedMeters: progressed,
      remainingMeters: remaining,
      estimatedRemainingSeconds: remSecs,
      inTunnelDropout: false,
      pacing: pacing,
    );
  }

  Future<void> _completeActiveSection({
    required HighwaySection section,
    required double finalAverageSpeedKmh,
    required int durationSeconds,
    required DateTime completedAt,
  }) async {
    final summary = CompletedSectionSummary(
      section: section,
      finalAverageSpeedKmh: finalAverageSpeedKmh,
      durationSeconds: durationSeconds,
      completedAt: completedAt,
    );

    ref.read(fieldLoggerProvider).log(
          'EXIT',
          '${section.highway} ${section.routeArrowName} | final=${summary.roundedAvgKmh}km/h (limit ${section.speedLimitKmh}) dur=${durationSeconds}s',
        );
    _speakIfEnabled(
      'Konec odseka. Končno povprečje ${summary.roundedAvgKmh} kilometrov na uro.',
      kind: 'exit',
    );

    state = state.copyWith(
      phase: DrivePhase.completed,
      averageSpeedKmh: finalAverageSpeedKmh,
      progressedMeters: section.lengthMeters.toDouble(),
      remainingMeters: 0.0,
      estimatedRemainingSeconds: 0,
      inTunnelDropout: false,
      completedSummary: summary,
    );
    _publishToCar();

    try {
      await ref.read(historyRepositoryProvider).saveCompletedSection(summary);
    } catch (_) {
      // Keep UI responsive in mocked test environments.
    }

    _autoDismissTimer?.cancel();
    _autoDismissTimer = Timer(_completedSheetAutoDismiss, dismissCompletedSheet);
  }

  void dismissCompletedSheet() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    if (!ref.mounted) return;
    if (state.phase != DrivePhase.completed) return;

    final defaultNext = _sections.isNotEmpty ? _sections.first : state.nextSection;
    state = state.copyWith(
      phase: DrivePhase.standby,
      clearActiveSection: true,
      clearEntryTimestamp: true,
      elapsedSeconds: 0.0,
      progressedMeters: 0.0,
      remainingMeters: 0.0,
      estimatedRemainingSeconds: 0,
      inTunnelDropout: false,
      clearPacing: true,
      clearCompletedSummary: true,
      nextSection: defaultNext,
    );
    _publishToCar();
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!ref.mounted) return;
      if (state.phase != DrivePhase.active) return;
      if (state.isDebugOverride && !_isSimulationRunning) return;

      final entryTs = state.entryTimestamp;
      final section = state.activeSection;
      if (entryTs == null || section == null) return;

      final now = DateTime.now();
      final elapsedSec = math.max(
        1.0,
        now.difference(entryTs).inMilliseconds / 1000.0,
      );
      final staleSec = _lastFixReceivedAt != null
          ? now.difference(_lastFixReceivedAt!).inMilliseconds / 1000.0
          : _tunnelDropoutThresholdSec + 1.0;

      if (staleSec >= _tunnelDropoutThresholdSec) {
        if (!state.inTunnelDropout) {
          ref.read(fieldLoggerProvider).log(
                'TUNNEL',
                'GPS signal lost (${staleSec.toStringAsFixed(1)}s) · elapsed timer running',
              );
        }
        final remaining =
            (section.lengthMeters - state.progressedMeters).clamp(
          0.0,
          section.lengthMeters.toDouble(),
        );
        final pacing = PacingCalculator.calculate(
          totalLengthMeters: section.lengthMeters.toDouble(),
          speedLimitKmh: section.speedLimitKmh,
          elapsedSeconds: elapsedSec,
          remainingMeters: remaining,
          currentAverageKmh: state.averageSpeedKmh,
        );
        state = state.copyWith(
          gpsState: GpsSignalState.tunnel,
          inTunnelDropout: true,
          elapsedSeconds: elapsedSec,
          pacing: pacing,
        );
        _publishToCar();
      }
    });
  }

  void _speakIfEnabled(
    String text, {
    bool timeSensitive = false,
    String kind = 'enter',
  }) {
    if (!ref.read(voiceAlertsEnabledProvider)) return;
    ref.read(fieldLoggerProvider).log('AUDIO_DUCK', '[$kind] $text');
    unawaited(
      ref
          .read(nativeEngineBridgeProvider)
          .speakAlert(text, timeSensitive: timeSensitive, kind: kind),
    );
  }

  // ---------------------------------------------------------------------------
  // Demo / GPX Drive Mode (available for reviewers on iPads without GPS + field QA)
  // ---------------------------------------------------------------------------

  Future<void> applyDebugPreset(DebugPreset preset) async {
    _stopSimulationInternal();
    _autoDismissTimer?.cancel();

    final trojane = _findSectionById('a1-podmilj-locica-mb');
    if (trojane == null) return;

    ref.read(fieldLoggerProvider).log('DEMO_PRESET', preset.name);

    switch (preset) {
      case DebugPreset.standby:
        state = state.copyWith(
          phase: DrivePhase.standby,
          manualDriveActive: true,
          gpsState: GpsSignalState.simulated,
          currentSpeedKmh: 124,
          averageSpeedKmh: 0,
          clearActiveSection: true,
          clearEntryTimestamp: true,
          elapsedSeconds: 0,
          progressedMeters: 0,
          remainingMeters: 0,
          estimatedRemainingSeconds: 0,
          inTunnelDropout: false,
          clearPacing: true,
          nextSection: trojane,
          distanceToNextMeters: 3400,
          etaToNextSeconds: 99,
          clearCompletedSummary: true,
          isDebugOverride: true,
        );
      case DebugPreset.activeSafe:
        final total = trojane.lengthMeters.toDouble();
        const rem = 3200.0;
        final progressed = total - rem;
        const avg = 96.0;
        final elapsed = progressed / (avg / 3.6);
        final pacing = PacingCalculator.calculate(
          totalLengthMeters: total,
          speedLimitKmh: trojane.speedLimitKmh,
          elapsedSeconds: elapsed,
          remainingMeters: rem,
          currentAverageKmh: avg,
        );
        state = state.copyWith(
          phase: DrivePhase.active,
          manualDriveActive: true,
          gpsState: GpsSignalState.simulated,
          currentSpeedKmh: 98,
          averageSpeedKmh: avg,
          activeSection: trojane,
          entryTimestamp: DateTime.now().subtract(
            Duration(seconds: elapsed.round()),
          ),
          elapsedSeconds: elapsed,
          progressedMeters: progressed,
          remainingMeters: rem,
          estimatedRemainingSeconds: (rem / (98 / 3.6)).round(),
          inTunnelDropout: false,
          pacing: pacing,
          clearCompletedSummary: true,
          isDebugOverride: true,
        );
      case DebugPreset.activeOver:
        final total = trojane.lengthMeters.toDouble();
        const rem = 3200.0;
        final progressed = total - rem;
        const avg = 105.0;
        final elapsed = progressed / (avg / 3.6);
        final pacing = PacingCalculator.calculate(
          totalLengthMeters: total,
          speedLimitKmh: trojane.speedLimitKmh,
          elapsedSeconds: elapsed,
          remainingMeters: rem,
          currentAverageKmh: avg,
        );
        state = state.copyWith(
          phase: DrivePhase.active,
          manualDriveActive: true,
          gpsState: GpsSignalState.simulated,
          currentSpeedKmh: 114,
          averageSpeedKmh: avg,
          activeSection: trojane,
          entryTimestamp: DateTime.now().subtract(
            Duration(seconds: elapsed.round()),
          ),
          elapsedSeconds: elapsed,
          progressedMeters: progressed,
          remainingMeters: rem,
          estimatedRemainingSeconds: (rem / (114 / 3.6)).round(),
          inTunnelDropout: false,
          pacing: pacing,
          clearCompletedSummary: true,
          isDebugOverride: true,
        );
      case DebugPreset.completed:
        final wasOver = state.averageSpeedKmh > trojane.speedLimitKmh;
        final finalAvg = wasOver ? 103.0 : 97.0;
        final durationSec = (trojane.lengthMeters / (finalAvg / 3.6)).round();
        state = state.copyWith(
          manualDriveActive: true,
          gpsState: GpsSignalState.simulated,
          activeSection: trojane,
          isDebugOverride: true,
        );
        await _completeActiveSection(
          section: trojane,
          finalAverageSpeedKmh: finalAvg,
          durationSeconds: durationSec,
          completedAt: DateTime.now(),
        );
        return;
    }
    _publishToCar();
  }

  /// Starts a realistic simulated drive along any Slovenian section (defaults to A1 Podmilj – Ločica).
  Future<void> startSectionSimulation({
    String sectionId = 'a1-podmilj-locica-mb',
    double? speedKmh,
  }) async {
    if (_sections.isEmpty) {
      _sections = await ref.read(sectionRepositoryProvider).loadSections();
      if (!ref.mounted) return;
    }
    final target = _findSectionById(sectionId);
    if (target == null) return;

    _gpsSubscription?.cancel();
    _autoDismissTimer?.cancel();
    _smoothedSpeedKmh = speedKmh ?? _simSpeedKmh;
    _simSpeedKmh = _smoothedSpeedKmh;
    _isSimulationRunning = true;

    ref.read(fieldLoggerProvider).log(
          'DEMO_DRIVE',
          'Start ${target.highway} ${target.name} @ ${_simSpeedKmh.round()} km/h',
        );

    state = DriveState.initial(defaultNextSection: target).copyWith(
      manualDriveActive: true,
      gpsState: GpsSignalState.simulated,
      isDebugOverride: true,
      currentSpeedKmh: _simSpeedKmh,
    );

    final mockGps = ref.read(mockGpsServiceProvider);
    _gpsSubscription = mockGps
        .startSectionDrive(
          target,
          initialSpeedKmh: _simSpeedKmh,
          startOffsetMeters: -30.0,
        )
        .listen(
          processFix,
          onDone: () {
            _isSimulationRunning = false;
          },
        );
    _publishToCar();
  }

  void setSimulationSpeed(double speedKmh) {
    _simSpeedKmh = speedKmh.clamp(60.0, 180.0);
    ref.read(mockGpsServiceProvider).setSpeedKmh(_simSpeedKmh);
  }

  void simulateTunnelDropout({int seconds = 10}) {
    ref.read(fieldLoggerProvider).log(
          'DEMO_TUNNEL',
          'Simulating ${seconds}s GPS dropout in Trojane tunnel',
        );
    final mockGps = ref.read(mockGpsServiceProvider);
    if (_isSimulationRunning) {
      mockGps.triggerTunnelDropout(seconds: seconds);
    } else if (state.phase == DrivePhase.active) {
      state = state.copyWith(
        gpsState: GpsSignalState.tunnel,
        inTunnelDropout: true,
      );
      _publishToCar();
      Timer(Duration(seconds: seconds), () {
        if (!ref.mounted) return;
        if (state.phase == DrivePhase.active && state.inTunnelDropout) {
          state = state.copyWith(
            gpsState: GpsSignalState.simulated,
            inTunnelDropout: false,
          );
          _publishToCar();
        }
      });
    }
  }

  HighwaySection? _findSectionById(String id) {
    for (final s in _sections) {
      if (s.id == id) return s;
    }
    return _sections.isNotEmpty ? _sections.first : null;
  }

  void _stopSimulationInternal() {
    _isSimulationRunning = false;
    ref.read(mockGpsServiceProvider).stop();
  }

  void _publishToCar() {
    unawaited(ref.read(carDisplayBridgeProvider).publishDriveState(state));
  }

  void _disposeResources() {
    _gpsSubscription?.cancel();
    _heartbeatTimer?.cancel();
    _autoDismissTimer?.cancel();
  }
}

final driveControllerProvider = NotifierProvider<DriveController, DriveState>(
  DriveController.new,
);
