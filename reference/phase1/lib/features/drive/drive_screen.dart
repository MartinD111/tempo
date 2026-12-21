import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pacing_calculator.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/models/drive_state.dart';
import '../../data/models/highway_section.dart';
import '../../data/services/native_engine_bridge.dart';
import '../onboarding/location_disclosure_screen.dart';
import '../settings/settings_sheet.dart';
import 'state/drive_controller.dart';
import 'widgets/pacing_pill.dart';
import 'widgets/speedometer_ring.dart';

/// Main automotive `Vožnja` tab: pure precision numbers + clean native iOS widgets,
/// zero dot-pills, crisp single-line speedometer calibration link.
class DriveScreen extends ConsumerWidget {
  const DriveScreen({super.key});

  Future<void> _handleManualToggle(
    BuildContext context,
    WidgetRef ref,
    DriveState drive,
  ) async {
    final controller = ref.read(driveControllerProvider.notifier);

    if (drive.manualDriveActive) {
      await controller.stopManualDrive();
      return;
    }

    final disclosureAccepted = ref.read(disclosureAcceptedProvider);
    if (!disclosureAccepted) {
      final accepted = await LocationDisclosureScreen.showModal(context);
      if (!accepted || !context.mounted) return;
      await controller.acceptDisclosureAndStartDrive();
      return;
    }

    if (drive.permissionOutcome == GpsPermissionOutcome.deniedForever) {
      final proceedToSettings = await LocationDisclosureScreen.showModal(
        context,
        forSettings: true,
      );
      if (!proceedToSettings || !context.mounted) return;
      await ref.read(nativeEngineBridgeProvider).openAppSettings();
      return;
    }

    await controller.startManualDrive(requestIfNeeded: true);
  }

  Future<void> _handleOpenLocationSettings(
    BuildContext context,
    WidgetRef ref,
  ) async {
    // Prominent Disclosure must precede ANY settings redirect (Google Play rule).
    final proceed = await LocationDisclosureScreen.showModal(
      context,
      forSettings: true,
    );
    if (!proceed || !context.mounted) return;
    await ref.read(nativeEngineBridgeProvider).openAppSettings();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drive = ref.watch(driveControllerProvider);
    final glass = context.glass;
    final activeSec = drive.activeSection ?? drive.completedSummary?.section;
    final heroSpeed = drive.isStandby
        ? drive.currentSpeedKmh
        : (drive.isCompleted && drive.completedSummary != null
            ? drive.completedSummary!.finalAverageSpeedKmh
            : drive.averageSpeedKmh);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - 16,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                // Top spacer to visually center the speedometer in the free space
                const SizedBox(height: 6),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Precision speedometer ring
                    SpeedometerRing(
                      ringFraction: drive.ringFraction,
                      displaySpeedKmh: heroSpeed,
                      isActive: drive.isActive,
                      status: drive.semanticStatus,
                      manualDriveActive: drive.manualDriveActive,
                    ),
                    if (drive.isStandby) ...<Widget>[
                      // Clean single-line native iOS blue info trigger (NO bulky 2-line pill!)
                      SpringPress(
                        onTap: () => showSpeedometerCalibrationSheet(context),
                        semanticLabel: 'Zakaj GPS kaže manj kot števec v avtu',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                LucideIcons.info,
                                size: 13.5,
                                color: glass.blue,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Števec ~130 · Zakaj GPS kaže manj?',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: glass.blue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (drive.isStandby &&
                        drive.gpsErrorHint != null) ...<Widget>[
                      const SizedBox(height: 8),
                      _StandbyHintBanner(
                        message: drive.gpsErrorHint!,
                        actionLabel: drive.permissionOutcome ==
                                GpsPermissionOutcome.deniedForever
                            ? 'Nastavitve'
                            : null,
                        onAction: drive.permissionOutcome ==
                                GpsPermissionOutcome.deniedForever
                            ? () => _handleOpenLocationSettings(context, ref)
                            : null,
                      ),
                    ],
                    if (drive.isStandby &&
                        drive.backgroundKillDetected) ...<Widget>[
                      const SizedBox(height: 8),
                      _StandbyHintBanner(
                        message:
                            'Telefon je prekinil ozadje · preveri baterijo',
                        actionLabel: 'Baterija',
                        onAction: () => ref
                            .read(nativeEngineBridgeProvider)
                            .openBatterySettings(),
                      ),
                    ],
                  ],
                ),
                // Lower widget stack morphing smoothly between Standby & Active details
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    switchInCurve: const Cubic(0.32, 0.72, 0.0, 1.0),
                    switchOutCurve: Curves.easeOutCubic,
                    child: drive.isActive && activeSec != null
                        ? _ActiveDetailsGroup(
                            key: ValueKey<String>('details_${activeSec.id}'),
                            drive: drive,
                            section: activeSec,
                          )
                        : _StandbyWidgetsGroup(
                            key: const ValueKey<String>('standby_group'),
                            drive: drive,
                            onToggleManual: () =>
                                _handleManualToggle(context, ref, drive),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StandbyWidgetsGroup extends StatelessWidget {
  const _StandbyWidgetsGroup({
    super.key,
    required this.drive,
    required this.onToggleManual,
  });

  final DriveState drive;
  final VoidCallback onToggleManual;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final safe = glass.semantic(SpeedStatus.safe);
    final over = glass.semantic(SpeedStatus.over);
    final isRunning = drive.manualDriveActive;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Clean full-width native iOS Manual Drive action row (zero dot-pills!)
        RiseIn(
          child: SpringPress(
            onTap: onToggleManual,
            semanticLabel: isRunning ? 'Ustavi vožnjo' : 'Začni vožnjo',
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isRunning ? glass.card : safe.base,
                borderRadius: BorderRadius.circular(18),
                border: isRunning
                    ? Border.all(color: glass.border, width: 0.75)
                    : null,
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: isRunning
                          ? over.soft
                          : Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      isRunning ? LucideIcons.square : LucideIcons.play,
                      size: 14,
                      color: isRunning ? over.text : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isRunning
                          ? (drive.isDebugOverride
                              ? 'Ustavi demo vožnjo'
                              : 'Ustavi merjenje vožnje')
                          : 'Začni vožnjo',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: isRunning ? glass.text : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isRunning ? 'Ustavi' : 'Ročni način',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isRunning
                          ? over.text
                          : Colors.white.withValues(alpha: 0.90),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _StandbyNextSectionCard(drive: drive),
      ],
    );
  }
}

class _StandbyHintBanner extends StatelessWidget {
  const _StandbyHintBanner({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final warn = context.glass.semantic(SpeedStatus.warn);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: warn.soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(LucideIcons.triangleAlert, size: 15, color: warn.text),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: warn.text,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(width: 8),
            SpringPress(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.glass.blue,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActiveDetailsGroup extends StatelessWidget {
  const _ActiveDetailsGroup({
    super.key,
    required this.drive,
    required this.section,
  });

  final DriveState drive;
  final HighwaySection section;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final semantic = glass.semantic(
      drive.inTunnelDropout ? SpeedStatus.warn : drive.semanticStatus,
    );
    final pacing = drive.pacing ??
        PacingCalculator.calculate(
          totalLengthMeters: section.lengthMeters.toDouble(),
          speedLimitKmh: section.speedLimitKmh,
          elapsedSeconds: drive.elapsedSeconds,
          remainingMeters: drive.remainingMeters,
          currentAverageKmh: drive.averageSpeedKmh,
        );

    final elapsedMin = (drive.elapsedSeconds / 60).floor();
    final elapsedSec = (drive.elapsedSeconds % 60).round();
    final elapsedFormatted =
        '${elapsedMin.toString().padLeft(2, '0')}:${elapsedSec.toString().padLeft(2, '0')}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Dual native iOS metric tiles
        RiseIn(
          child: Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  height: 76,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: glass.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: glass.border, width: 0.75),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        drive.inTunnelDropout
                            ? 'Čas od vstopa'
                            : 'Trenutna GPS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: glass.sub,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Text(
                            drive.inTunnelDropout
                                ? elapsedFormatted
                                : '${drive.currentSpeedKmh.round()}',
                            style: AppTypography.metricValue(glass.text),
                          ),
                          if (!drive.inTunnelDropout) ...<Widget>[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'km/h',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: glass.sub,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 76,
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
                  decoration: BoxDecoration(
                    color: glass.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: glass.border, width: 0.75),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Omejitev',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: glass.sub,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'na odseku',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: glass.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      SpeedLimitSign(
                        limitKmh: section.speedLimitKmh,
                        diameter: 46,
                        borderWidth: 5,
                        fontSize: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Smart Pacing / Tunnel guidance widget
        RiseIn(
          child: PacingPill(
            pacing: pacing,
            status: drive.semanticStatus,
            inTunnelDropout: drive.inTunnelDropout,
          ),
        ),
        const SizedBox(height: 10),
        // Remaining distance & section progress card
        RiseIn(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: glass.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: glass.border, width: 0.75),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      'Še ${SlovenianFormatters.metersToKm1(drive.remainingMeters)} km',
                      style: AppTypography.tabularBody(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: glass.text,
                      ),
                    ),
                    Text(
                      SlovenianFormatters.durationMinSec(
                        drive.estimatedRemainingSeconds,
                      ),
                      style: AppTypography.tabularBody(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: glass.sub,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 6,
                    width: double.infinity,
                    color: glass.track,
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 520),
                      curve: const Cubic(0.32, 0.72, 0.0, 1.0),
                      tween: Tween<double>(end: drive.progressFraction),
                      builder: (BuildContext context, double pct, Widget? _) {
                        return FractionallySizedBox(
                          widthFactor: pct.clamp(0.0, 1.0),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 400),
                            height: 6,
                            decoration: BoxDecoration(
                              color: semantic.base,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        section.entryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: glass.sub,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        section.exitLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: glass.sub,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StandbyNextSectionCard extends StatelessWidget {
  const _StandbyNextSectionCard({required this.drive});

  final DriveState drive;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final next = drive.nextSection;
    if (next == null) {
      return const SizedBox.shrink();
    }

    final distKmText = drive.distanceToNextMeters != null
        ? '${SlovenianFormatters.metersToKm1(drive.distanceToNextMeters!)} km'
        : '${SlovenianFormatters.km1(next.lengthKm)} km';
    final etaHint = drive.etaToNextSeconds != null
        ? 'čez ${SlovenianFormatters.durationMinSec(drive.etaToNextSeconds!)}'
        : next.direction;

    return RiseIn(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: glass.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: glass.border, width: 0.75),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                HighwayBadge(
                  highway: next.highway,
                  height: 22,
                  fontSize: 11,
                ),
                const SizedBox(width: 8),
                Text(
                  'NASLEDNJI ODSEK',
                  style: AppTypography.heroLabel(glass.sub),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        next.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: glass.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Text(
                            distKmText,
                            style: AppTypography.approachValue(glass.text),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              etaHint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.tabularBody(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: glass.sub,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SpeedLimitSign(
                  limitKmh: next.speedLimitKmh,
                  diameter: 46,
                  borderWidth: 5,
                  fontSize: 16,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
