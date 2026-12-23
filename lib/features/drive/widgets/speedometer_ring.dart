import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/section_engine.dart';
import '../../strings.dart';

class SpeedometerRing extends StatelessWidget {
  const SpeedometerRing({
    super.key,
    required this.ringFraction,
    required this.displaySpeedKmh,
    required this.isActive,
    required this.status,
    this.manualDriveActive = true,
    this.label,
  });

  final double ringFraction;
  final double? displaySpeedKmh;
  final bool isActive;
  final SpeedStatus status;
  final bool manualDriveActive;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final semantic = glass.semantic(status);
    final arcTargetColor = isActive
        ? semantic.base
        : (manualDriveActive ? glass.blue : glass.track);
    final heroColor = isActive ? semantic.text : glass.text;
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration = disableMotion
        ? Duration.zero
        : const Duration(milliseconds: 520);

    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          TweenAnimationBuilder<double>(
            duration: animDuration,
            curve: const Cubic(0.32, 0.72, 0.0, 1.0),
            tween: Tween<double>(end: ringFraction.clamp(0.012, 1.0)),
            builder: (BuildContext context, double animatedFrac, Widget? _) {
              return TweenAnimationBuilder<Color?>(
                duration: animDuration,
                curve: Curves.easeOutCubic,
                tween: ColorTween(end: arcTargetColor),
                builder: (BuildContext context, Color? arcColor, Widget? _) {
                  return TweenAnimationBuilder<double>(
                    duration: disableMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    tween: Tween<double>(end: isActive ? 1.0 : 0.0),
                    builder:
                        (BuildContext context, double tickOpacity, Widget? _) {
                          return CustomPaint(
                            size: const Size.square(240),
                            painter: _SpeedometerRingPainter(
                              fraction: animatedFrac,
                              trackColor: glass.track,
                              arcColor: arcColor ?? arcTargetColor,
                              tickColor: glass.text,
                              tickOpacity: tickOpacity,
                            ),
                          );
                        },
                  );
                },
              );
            },
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label ??
                      (isActive
                          ? context.words('POVPREČNA HITROST', 'AVERAGE SPEED')
                          : context.words('GPS HITROST', 'GPS SPEED')),
                  style: AppTypography.heroLabel(glass.sub),
                ),
                const SizedBox(height: 4),
                Text(
                  displaySpeedKmh == null
                      ? '—'
                      : '${roundKmh(displaySpeedKmh!)}',
                  style: AppTypography.heroNumber(heroColor),
                ),
                const SizedBox(height: 4),
                Text(
                  'km/h',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: glass.sub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedometerRingPainter extends CustomPainter {
  _SpeedometerRingPainter({
    required this.fraction,
    required this.trackColor,
    required this.arcColor,
    required this.tickColor,
    required this.tickOpacity,
  });

  final double fraction;
  final Color trackColor;
  final Color arcColor;
  final Color tickColor;
  final double tickOpacity;

  static const double _radius = 104.0;
  static const double _strokeWidth = 11.0;
  static const double _startAngleRad = 135.0 * math.pi / 180.0;
  static const double _sweepTotalRad = 270.0 * math.pi / 180.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: _radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, _startAngleRad, _sweepTotalRad, false, trackPaint);

    final arcPaint = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      _startAngleRad,
      _sweepTotalRad * fraction,
      false,
      arcPaint,
    );

    if (tickOpacity > 0.01) {
      const limitAngleRad = _startAngleRad + (1.0 / 1.3) * _sweepTotalRad;
      final tx = center.dx + _radius * math.cos(limitAngleRad);
      final ty = center.dy + _radius * math.sin(limitAngleRad);

      final dotPaint = Paint()
        ..color = tickColor.withValues(alpha: tickOpacity)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(tx, ty), 4.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedometerRingPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.arcColor != arcColor ||
        oldDelegate.tickColor != tickColor ||
        oldDelegate.tickOpacity != tickOpacity;
  }
}
