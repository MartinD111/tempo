import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/pacing_calculator.dart';

/// Smart Pacing guidance pill with pulsing red alert halo when over limit
/// and smooth semantic color transitions (`#10B981` / `#F59E0B` / `#EF4444`).
class PacingPill extends StatefulWidget {
  const PacingPill({
    super.key,
    required this.pacing,
    required this.status,
    required this.inTunnelDropout,
  });

  final PacingGuidance pacing;
  final SpeedStatus status;
  final bool inTunnelDropout;

  @override
  State<PacingPill> createState() => _PacingPillState();
}

class _PacingPillState extends State<PacingPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.pacing.isOverLimit) {
      _pulseController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PacingPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pacing.isOverLimit && !_pulseController.isAnimating) {
      _pulseController.repeat();
    } else if (!widget.pacing.isOverLimit && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final semantic = glass.semantic(widget.status);
    final disableMotion = MediaQuery.disableAnimationsOf(context);

    final IconData icon;
    final String text;

    if (widget.pacing.isOverLimit) {
      icon = Icons.south_rounded;
      if (widget.pacing.isRecoverable) {
        text = 'Za varno povprečje vozi ${widget.pacing.targetSpeedKmh} km/h';
      } else {
        text = 'Prekoračitev neizogibna · zmanjšaj hitrost';
      }
    } else if (widget.status == SpeedStatus.warn) {
      icon = Icons.speed_rounded;
      text = 'Na meji omejitve · +${widget.pacing.reserveKmh} km/h rezerve';
    } else {
      icon = Icons.check_rounded;
      text = 'V varnem območju · +${widget.pacing.reserveKmh} km/h rezerve';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AnimatedBuilder(
          animation: _pulseController,
          builder: (BuildContext context, Widget? child) {
            final List<BoxShadow> shadows;
            if (widget.pacing.isOverLimit && !disableMotion) {
              // Matches @keyframes pulse: 0% 0px alpha 0.5 -> 50% 12px alpha 0 -> 100% 0
              final v = _pulseController.value;
              final spread = v < 0.5 ? 12.0 * (v * 2.0) : 0.0;
              final alpha = v < 0.5 ? 0.5 * (1.0 - v * 2.0) : 0.0;
              shadows = <BoxShadow>[
                BoxShadow(
                  color: GlassThemeTokens.overRed.withValues(alpha: alpha),
                  spreadRadius: spread,
                  blurRadius: 0,
                ),
              ];
            } else {
              shadows = const <BoxShadow>[];
            }
            return DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                boxShadow: shadows,
              ),
              child: child,
            );
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: semantic.soft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: semantic.line, width: 1.0),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 18, color: semantic.text),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: AppTypography.tabularBody(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: semantic.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: widget.inTunnelDropout
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: glass.semantic(SpeedStatus.warn).soft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: glass.semantic(SpeedStatus.warn).line,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.sensors_off_rounded,
                          size: 13,
                          color: glass.semantic(SpeedStatus.warn).text,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Tunel / čakam GPS · čas teče naprej',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: glass.semantic(SpeedStatus.warn).text,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
