import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/pacing_calculator.dart';
import '../../../core/utils/slovenian_formatters.dart';
import '../../../domain/section_engine.dart';
import '../../strings.dart';
import 'speedometer_ring.dart';

/// Shows current speed alongside the relevant section or trip average.
class DualSpeedDisplay extends StatelessWidget {
  const DualSpeedDisplay({
    super.key,
    required this.currentKmh,
    required this.averageKmh,
    required this.status,
    required this.isActive,
    this.showTripAverage = false,
    this.tripAverageKmh,
    this.testCurrentPlusThree = false,
    this.limitKmh,
    this.lengthMeters,
    this.remainingMeters,
    this.elapsedSeconds,
  });

  final double? currentKmh;
  final double? averageKmh;
  final SpeedStatus status;
  final bool isActive;
  final bool showTripAverage;
  final double? tripAverageKmh;
  final bool testCurrentPlusThree;
  final double? limitKmh;
  final double? lengthMeters;
  final double? remainingMeters;
  final double? elapsedSeconds;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final overSemantic = glass.semantic(SpeedStatus.over);
    final disableMotion = MediaQuery.disableAnimationsOf(context);

    final hasAverage = isActive && averageKmh != null;
    final showsCurrent = isActive && !hasAverage;
    final rawCurrent = currentKmh;
    final displayedCurrent =
        testCurrentPlusThree && rawCurrent != null && rawCurrent > 0
        ? rawCurrent + 3
        : rawCurrent;
    final currentLabel = testCurrentPlusThree
        ? t('TRENUTNA · TEST +3', 'CURRENT · TEST +3')
        : t('TRENUTNA', 'CURRENT');
    final limit = limitKmh;
    final ringFrac = hasAverage
        ? averageKmh! / (limit != null && limit > 0 ? limit * 1.3 : 160)
        : (isActive ? ((displayedCurrent ?? 0) / 160) : 0.0);

    final PacingGuidance? pacing =
        (isActive &&
            averageKmh != null &&
            limitKmh != null &&
            lengthMeters != null &&
            remainingMeters != null &&
            elapsedSeconds != null)
        ? PacingCalculator.calculate(
            totalLengthMeters: lengthMeters!,
            speedLimitKmh: limitKmh!.round(),
            elapsedSeconds: elapsedSeconds!,
            remainingMeters: remainingMeters!,
            currentAverageKmh: averageKmh!,
          )
        : null;

    final showOverLimitBanner = pacing != null && pacing.isOverLimit;
    final compactKmh = showsCurrent ? tripAverageKmh : displayedCurrent;
    final compactText = isActive
        ? (compactKmh == null ? '—' : '${roundKmh(compactKmh)}')
        : '0';
    final compactLabel = showsCurrent
        ? t('POVPREČJE VOŽNJE', 'TRIP AVERAGE')
        : currentLabel;

    final pacingBanner = showOverLimitBanner
        ? Padding(
            key: ValueKey<String>(
              'over_${pacing.isRecoverable}_${pacing.targetSpeedKmh}',
            ),
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: overSemantic.base,
                borderRadius: BorderRadius.circular(20),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: overSemantic.base.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      LucideIcons.arrowDown,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          pacing.isRecoverable
                              ? t(
                                  'Za varno povprečje vozi ${pacing.targetSpeedKmh} km/h',
                                  'Drive ${pacing.targetSpeedKmh} km/h to stay within limit',
                                )
                              : t(
                                  'Prekoračitev neizogibna · postopoma zmanjšaj',
                                  'Over limit unavoidable · slow down gradually',
                                ),
                          style: AppTypography.tabularBody(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (remainingMeters != null) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            t(
                              'Preostalo še ${SlovenianFormatters.metersToKm1(remainingMeters!)} km',
                              '${(remainingMeters! / 1000.0).toStringAsFixed(1)} km remaining',
                            ),
                            style: AppTypography.tabularBody(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
        : const SizedBox.shrink(key: ValueKey<String>('pacing_hidden'));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Center(
          child: SpeedometerRing(
            ringFraction: ringFrac,
            displaySpeedKmh: showsCurrent
                ? displayedCurrent
                : (isActive ? averageKmh : 0),
            isActive: hasAverage,
            status: hasAverage ? status : SpeedStatus.idle,
            manualDriveActive: isActive,
            label: showsCurrent
                ? currentLabel
                : hasAverage
                ? t('POVPREČJE ODSEKA', 'SECTION AVERAGE')
                : t('POVPREČNA', 'AVERAGE'),
          ),
        ),
        if (!showsCurrent || showTripAverage) ...<Widget>[
          const SizedBox(height: 8),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(compactLabel, style: AppTypography.heroLabel(glass.sub)),
                  const SizedBox(width: 10),
                  Text(
                    compactText,
                    style: AppTypography.metricValue(
                      isActive ? glass.text : glass.sub,
                    ).copyWith(fontSize: isActive ? 36 : null),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'km/h',
                    style: TextStyle(
                      fontSize: isActive ? 14 : 12.5,
                      fontWeight: FontWeight.w600,
                      color: glass.sub,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (disableMotion)
          pacingBanner
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: const Cubic(0.32, 0.72, 0.0, 1.0),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: pacingBanner,
            ),
          ),
      ],
    );
  }
}
