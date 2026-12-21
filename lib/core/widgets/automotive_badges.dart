import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Official Slovenian motorway/expressway shield (`A1`/`A2` green `#0F8A4B`, `H4` blue `#1D5FD0`).
class HighwayBadge extends StatelessWidget {
  const HighwayBadge({
    super.key,
    required this.highway,
    this.height = 24.0,
    this.fontSize = 12.0,
  });

  final String highway;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      constraints: const BoxConstraints(minWidth: 32.0),
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      decoration: BoxDecoration(
        color: GlassThemeTokens.highwayBadgeColor(highway),
        borderRadius: BorderRadius.circular(7.0),
      ),
      alignment: Alignment.center,
      child: Text(
        highway,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.0,
          letterSpacing: -0.2,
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
    this.diameter = 46.0,
    this.borderWidth = 5.0,
    this.fontSize = 16.0,
  });

  final int limitKmh;
  final double diameter;
  final double borderWidth;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: Localizations.localeOf(context).languageCode == 'sl'
          ? 'Omejitev $limitKmh km/h'
          : 'Limit $limitKmh km/h',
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
