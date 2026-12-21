import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/pacing_calculator.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/models/drive_state.dart';
import '../../data/models/highway_section.dart';
import '../../data/services/native_engine_bridge.dart';
import '../onboarding/location_disclosure_screen.dart';
import '../settings/settings_sheet.dart';
import 'state/drive_controller.dart';
import 'widgets/pacing_pill.dart';
import 'widgets/speedometer_ring.dart';

/// Main automotive `Vožnja` tab combining `@design_reference.html` frosted glass
/// aesthetics with Phase 1 Manual Mode controls, speedometer calibration info,
/// and Google Play-compliant Prominent Disclosure gates.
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
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // Top status pill: Active section route OR Phase 1 Manual Mode CTA
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 450),
                      switchInCurve: const Cubic(0.34, 1.4, 0.64, 1.0),
                      switchOutCurve: Curves.easeOutCubic,
                      child: drive.isActive && activeSec != null
                          ? RiseIn(
                              key: ValueKey<String>('active_${activeSec.id}'),
                              child: _ActiveSectionPill(section: activeSec),
                            )
                          : RiseIn(
                              key: ValueKey<String>(
                                'manual_${drive.manualDriveActive}_${drive.gpsErrorHint != null}',
                              ),
                              child: _ManualModeControlPill(
                                drive: drive,
                                onToggle: () =>
                                    _handleManualToggle(context, ref, drive),
                              ),
                            ),
                    ),
                    if (drive.isStandby &&
                        drive.gpsErrorHint != null) ...<Widget>[
                      const SizedBox(height: 8),
                      _StandbyHintChip(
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
                      _StandbyHintChip(
                        message:
                            'Telefon je prekinil ozadje · preveri baterijo',
                        actionLabel: 'Baterija',
                        onAction: () => ref
                            .read(nativeEngineBridgeProvider)
                            .openBatterySettings(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    // Speedometer ring (always centered)
                    SpeedometerRing(
                      ringFraction: drive.ringFraction,
                      displaySpeedKmh: heroSpeed,
                      isActive: drive.isActive,
                      status: drive.semanticStatus,
                    ),
                    if (drive.isStandby) ...<Widget>[
                      const SizedBox(height: 8),
                      SpringPress(
                        onTap: () => showSpeedometerCalibrationSheet(context),
                        semanticLabel: 'Zakaj GPS kaže manj kot števec v avtu',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.info_outline_rounded,
                                size: 13,
                                color: glass.sub,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Zakaj GPS kaže manj kot števec?',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: glass.sub,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                // Lower section morphing smoothly between Standby & Active details
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  switchInCurve: const Cubic(0.34, 1.4, 0.64, 1.0),
                  switchOutCurve: Curves.easeOutCubic,
                  child: drive.isActive && activeSec != null
                      ? _ActiveDetailsGroup(
                          key: ValueKey<String>('details_${activeSec.id}'),
                          drive: drive,
                          section: activeSec,
                        )
                      : _StandbyNextSectionCard(
                          key: const ValueKey<String>('standby_card'),
                          drive: drive,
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

class _ManualModeControlPill extends StatelessWidget {
  const _ManualModeControlPill({
    required this.drive,
    required this.onToggle,
  });

  final DriveState drive;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final safe = glass.semantic(SpeedStatus.safe);
    final isRunning = drive.manualDriveActive;

    return SpringPress(
      onTap: onToggle,
      semanticLabel: isRunning ? 'Ustavi vožnjo' : 'Začni vožnjo',
      child: GlassSurface(
        height: 44,
        borderRadius: 999,
        color: isRunning ? safe.soft : glass.card,
        borderColor: isRunning ? safe.line : glass.border,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isRunning
                  ? Icons.stop_circle_outlined
                  : Icons.play_arrow_rounded,
              size: 18,
              color: isRunning ? safe.text : safe.base,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                isRunning
                    ? (drive.isDebugOverride
                        ? 'Demo vožnja aktivna · Ustavi'
                        : 'Vožnja aktivna · Ustavi')
                    : 'Začni vožnjo · ročni način',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isRunning ? safe.text : glass.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StandbyHintChip extends StatelessWidget {
  const _StandbyHintChip({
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
    return GlassSurface(
      borderRadius: 16,
      color: warn.soft,
      borderColor: warn.line,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.warning_amber_rounded, size: 15, color: warn.text),
          const SizedBox(width: 7),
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
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: warn.base.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: warn.text,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActiveSectionPill extends StatelessWidget {
  const _ActiveSectionPill({required this.section});

  final HighwaySection section;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return GlassSurface(
      height: 44,
      borderRadius: 999,
      padding: const EdgeInsets.fromLTRB(6, 0, 16, 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          HighwayBadge(
            highway: section.highway,
            height: 32,
            fontSize: 14,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              section.routeArrowName,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: glass.text,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${SlovenianFormatters.km1(section.lengthKm)} km',
            style: AppTypography.tabularBody(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: glass.sub,
            ),
          ),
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
    final semantic = glass.semantic(drive.semanticStatus);
    final pacing = drive.pacing ??
        PacingCalculator.calculate(
          totalLengthMeters: section.lengthMeters.toDouble(),
          speedLimitKmh: section.speedLimitKmh,
          elapsedSeconds: drive.elapsedSeconds,
          remainingMeters: drive.remainingMeters,
          currentAverageKmh: drive.averageSpeedKmh,
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Dual metric cards: Trenutna hitrost | Omejitev na odseku
        RiseIn(
          child: Row(
            children: <Widget>[
              Expanded(
                child: GlassSurface(
                  height: 76,
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Trenutna hitrost',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
                                ? '–'
                                : '${drive.currentSpeedKmh.round()}',
                            style: AppTypography.metricValue(glass.text),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'km/h',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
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
              const SizedBox(width: 12),
              Expanded(
                child: GlassSurface(
                  height: 76,
                  borderRadius: 22,
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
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
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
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
                        diameter: 54,
                        borderWidth: 6,
                        fontSize: 19,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Smart Pacing Pill
        RiseIn(
          child: PacingPill(
            pacing: pacing,
            status: drive.semanticStatus,
            inTunnelDropout: drive.inTunnelDropout,
          ),
        ),
        const SizedBox(height: 14),
        // Remaining distance & section progress card
        RiseIn(
          child: GlassSurface(
            borderRadius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: glass.text,
                      ),
                    ),
                    Text(
                      SlovenianFormatters.durationMinSec(
                        drive.estimatedRemainingSeconds,
                      ),
                      style: AppTypography.tabularBody(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: glass.sub,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 10,
                    width: double.infinity,
                    color: glass.track,
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      tween: Tween<double>(end: drive.progressFraction),
                      builder: (BuildContext context, double pct, Widget? _) {
                        return FractionallySizedBox(
                          widthFactor: pct.clamp(0.0, 1.0),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 700),
                            height: 10,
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
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Vstop · ${section.entryLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: glass.sub,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Izstop · ${section.exitLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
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
  const _StandbyNextSectionCard({
    super.key,
    required this.drive,
  });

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
        : '– km';
    final etaHint = drive.etaToNextSeconds != null
        ? ' · ${SlovenianFormatters.durationMinSec(drive.etaToNextSeconds!)}'
        : '';

    return RiseIn(
      child: GlassSurface(
        borderRadius: 24,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'NASLEDNJI ODSEK',
              style: AppTypography.heroLabel(glass.sub),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                HighwayBadge(
                  highway: next.highway,
                  height: 30,
                  fontSize: 14,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    next.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: glass.text,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'čez$etaHint',
                      style: AppTypography.tabularBody(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: glass.sub,
                      ),
                    ),
                    Text(
                      distKmText,
                      style: AppTypography.approachValue(glass.text),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Omejitev\n${next.speedLimitKmh} km/h',
                      textAlign: TextAlign.right,
                      style: AppTypography.tabularBody(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: glass.sub,
                      ),
                    ),
                    const SizedBox(width: 10),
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
          ],
        ),
      ),
    );
  }
}
