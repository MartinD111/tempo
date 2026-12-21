import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Slovenian motorway/expressway pill badge (`A1`/`A2` green `#0F8A4B`, `H4` blue `#1D5FD0`).
class HighwayBadge extends StatelessWidget {
  const HighwayBadge({
    super.key,
    required this.highway,
    this.height = 30.0,
    this.fontSize = 13.0,
  });

  final String highway;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      constraints: const BoxConstraints(minWidth: 40.0),
      padding: const EdgeInsets.symmetric(horizontal: 10.0),
      decoration: BoxDecoration(
        color: GlassThemeTokens.highwayBadgeColor(highway),
        borderRadius: BorderRadius.circular(999.0),
      ),
      alignment: Alignment.center,
      child: Text(
        highway,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1.0,
          fontFeatures: AppTypography.tabular,
        ),
      ),
    );
  }
}

/// Circular European / Slovenian speed limit traffic sign.
class SpeedLimitSign extends StatelessWidget {
  const SpeedLimitSign({
    super.key,
    required this.limitKmh,
    this.diameter = 54.0,
    this.borderWidth = 6.0,
    this.fontSize = 19.0,
  });

  final int limitKmh;
  final double diameter;
  final double borderWidth;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Omejitev $limitKmh km/h',
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(
            color: GlassThemeTokens.signRed,
            width: borderWidth,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          '$limitKmh',
          style: TextStyle(
            color: GlassThemeTokens.signInk,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            height: 1.0,
            fontFeatures: AppTypography.tabular,
          ),
        ),
      ),
    );
  }
}
