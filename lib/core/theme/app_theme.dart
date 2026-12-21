import 'dart:ui';

import 'package:flutter/material.dart';

/// Semantic driving status derived from comparing average speed to the section limit.
enum SpeedStatus {
  idle,
  safe,
  warn,
  over,
}

/// Semantic color tuple matching `@design_reference.html`.
@immutable
class SemanticPalette {
  const SemanticPalette({
    required this.base,
    required this.text,
    required this.soft,
    required this.line,
  });

  final Color base;
  final Color text;
  final Color soft;
  final Color line;

  static SemanticPalette lerp(SemanticPalette a, SemanticPalette b, double t) {
    return SemanticPalette(
      base: Color.lerp(a.base, b.base, t)!,
      text: Color.lerp(a.text, b.text, t)!,
      soft: Color.lerp(a.soft, b.soft, t)!,
      line: Color.lerp(a.line, b.line, t)!,
    );
  }
}

/// Frosted/liquid glass surface and typography tokens matching `@design_reference.html`.
@immutable
class GlassThemeTokens extends ThemeExtension<GlassThemeTokens> {
  const GlassThemeTokens({
    required this.isDark,
    required this.bg,
    required this.text,
    required this.sub,
    required this.card,
    required this.border,
    required this.track,
    required this.dock,
    required this.indicator,
    required this.sheet,
    required this.standbyGlowOpacity,
    required this.activeGlowOpacity,
  });

  final bool isDark;
  final Color bg;
  final Color text;
  final Color sub;
  final Color card;
  final Color border;
  final Color track;
  final Color dock;
  final Color indicator;
  final Color sheet;
  final double standbyGlowOpacity;
  final double activeGlowOpacity;

  static const GlassThemeTokens dark = GlassThemeTokens(
    isDark: true,
    bg: Color(0xFF06080B),
    text: Color(0xFFF5F7FA),
    sub: Color(0xFF9AA4B2),
    card: Color.fromRGBO(255, 255, 255, 0.06),
    border: Color.fromRGBO(255, 255, 255, 0.10),
    track: Color.fromRGBO(255, 255, 255, 0.10),
    dock: Color.fromRGBO(18, 22, 28, 0.72),
    indicator: Color.fromRGBO(255, 255, 255, 0.12),
    sheet: Color.fromRGBO(22, 26, 32, 0.92),
    standbyGlowOpacity: 0.16,
    activeGlowOpacity: 0.34,
  );

  static const GlassThemeTokens light = GlassThemeTokens(
    isDark: false,
    bg: Color(0xFFEEF1F5),
    text: Color(0xFF0B0F14),
    sub: Color(0xFF4B5563),
    card: Color.fromRGBO(255, 255, 255, 0.72),
    border: Color.fromRGBO(15, 23, 42, 0.09),
    track: Color.fromRGBO(15, 23, 42, 0.09),
    dock: Color.fromRGBO(255, 255, 255, 0.82),
    indicator: Color.fromRGBO(15, 23, 42, 0.07),
    sheet: Color.fromRGBO(255, 255, 255, 0.95),
    standbyGlowOpacity: 0.14,
    activeGlowOpacity: 0.24,
  );

  static const Color motorwayGreen = Color(0xFF0F8A4B);
  static const Color expresswayBlue = Color(0xFF1D5FD0);
  static const Color signRed = Color(0xFFE11D2E);
  static const Color signInk = Color(0xFF111111);
  static const Color safeGreen = Color(0xFF10B981);
  static const Color warnAmber = Color(0xFFF59E0B);
  static const Color overRed = Color(0xFFEF4444);

  /// Evaluates status using the exact ±2 km/h borderline band.
  static SpeedStatus statusFor(double averageSpeedKmh, int limitKmh) {
    final diff = averageSpeedKmh - limitKmh;
    if (diff > 2.0) return SpeedStatus.over;
    if (diff >= -2.0) return SpeedStatus.warn;
    return SpeedStatus.safe;
  }

  SemanticPalette semantic(SpeedStatus status) {
    switch (status) {
      case SpeedStatus.safe:
        return SemanticPalette(
          base: safeGreen,
          text: isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
          soft: const Color.fromRGBO(16, 185, 129, 0.14),
          line: const Color.fromRGBO(16, 185, 129, 0.45),
        );
      case SpeedStatus.warn:
        return SemanticPalette(
          base: warnAmber,
          text: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          soft: const Color.fromRGBO(245, 158, 11, 0.15),
          line: const Color.fromRGBO(245, 158, 11, 0.50),
        );
      case SpeedStatus.over:
        return SemanticPalette(
          base: overRed,
          text: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
          soft: const Color.fromRGBO(239, 68, 68, 0.15),
          line: const Color.fromRGBO(239, 68, 68, 0.55),
        );
      case SpeedStatus.idle:
        return SemanticPalette(
          base: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
          text: text,
          soft: Colors.transparent,
          line: Colors.transparent,
        );
    }
  }

  static Color highwayBadgeColor(String highway) {
    return highway.toUpperCase().startsWith('H') ? expresswayBlue : motorwayGreen;
  }

  @override
  GlassThemeTokens copyWith({
    bool? isDark,
    Color? bg,
    Color? text,
    Color? sub,
    Color? card,
    Color? border,
    Color? track,
    Color? dock,
    Color? indicator,
    Color? sheet,
    double? standbyGlowOpacity,
    double? activeGlowOpacity,
  }) {
    return GlassThemeTokens(
      isDark: isDark ?? this.isDark,
      bg: bg ?? this.bg,
      text: text ?? this.text,
      sub: sub ?? this.sub,
      card: card ?? this.card,
      border: border ?? this.border,
      track: track ?? this.track,
      dock: dock ?? this.dock,
      indicator: indicator ?? this.indicator,
      sheet: sheet ?? this.sheet,
      standbyGlowOpacity: standbyGlowOpacity ?? this.standbyGlowOpacity,
      activeGlowOpacity: activeGlowOpacity ?? this.activeGlowOpacity,
    );
  }

  @override
  GlassThemeTokens lerp(ThemeExtension<GlassThemeTokens>? other, double t) {
    if (other is! GlassThemeTokens) return this;
    return GlassThemeTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      bg: Color.lerp(bg, other.bg, t)!,
      text: Color.lerp(text, other.text, t)!,
      sub: Color.lerp(sub, other.sub, t)!,
      card: Color.lerp(card, other.card, t)!,
      border: Color.lerp(border, other.border, t)!,
      track: Color.lerp(track, other.track, t)!,
      dock: Color.lerp(dock, other.dock, t)!,
      indicator: Color.lerp(indicator, other.indicator, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      standbyGlowOpacity: lerpDouble(standbyGlowOpacity, other.standbyGlowOpacity, t)!,
      activeGlowOpacity: lerpDouble(activeGlowOpacity, other.activeGlowOpacity, t)!,
    );
  }
}

extension GlassThemeContext on BuildContext {
  GlassThemeTokens get glass =>
      Theme.of(this).extension<GlassThemeTokens>() ?? GlassThemeTokens.dark;
}

/// Shared automotive typography helpers with strict `tabularFigures()`.
abstract final class AppTypography {
  static const List<FontFeature> tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle heroNumber(Color color) => TextStyle(
        fontSize: 96,
        fontWeight: FontWeight.w800,
        height: 1.0,
        letterSpacing: -4.32,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle heroLabel(Color color) => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.96,
        color: color,
      );

  static TextStyle sheetFinalNumber(Color color) => TextStyle(
        fontSize: 64,
        fontWeight: FontWeight.w800,
        height: 1.0,
        letterSpacing: -2.88,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle screenTitle(Color color) => TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.9,
        color: color,
      );

  static TextStyle metricValue(Color color) => TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.84,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle approachValue(Color color) => TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.78,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle kpiValue(Color color) => TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle historyAvg(Color color) => TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle tabularBody({
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double? letterSpacing,
  }) =>
      TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        fontFeatures: tabular,
      );
}

/// Builds the Material 3 theme backed by [GlassThemeTokens].
ThemeData buildAppTheme({required bool isDark}) {
  final tokens = isDark ? GlassThemeTokens.dark : GlassThemeTokens.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: tokens.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: GlassThemeTokens.safeGreen,
      brightness: isDark ? Brightness.dark : Brightness.light,
      surface: tokens.bg,
    ),
    extensions: <ThemeExtension<dynamic>>[tokens],
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: tokens.text,
      displayColor: tokens.text,
    ),
  );
}
