import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Frosted/liquid glass container matching `@design_reference.html`
/// (`BackdropFilter` + alpha fill + crisp 1px border).
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 22.0,
    this.blurSigma = 20.0,
    this.padding,
    this.height,
    this.width,
    this.color,
    this.borderColor,
    this.boxShadow,
    this.duration = const Duration(milliseconds: 500),
  });

  final Widget child;
  final double borderRadius;
  final double blurSigma;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final double? width;
  final Color? color;
  final Color? borderColor;
  final List<BoxShadow>? boxShadow;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final radius = BorderRadius.circular(borderRadius);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: boxShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            width: width,
            height: height,
            padding: padding,
            decoration: BoxDecoration(
              color: color ?? glass.card,
              borderRadius: radius,
              border: Border.all(
                color: borderColor ?? glass.border,
                width: 1.0,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
