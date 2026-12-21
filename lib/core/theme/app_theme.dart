import 'dart:ui';

import 'package:flutter/material.dart';

/// Semantic driving status derived from comparing average speed to the section limit.
enum SpeedStatus {
  idle,
  safe,
  warn,
  over,
}

/// Semantic color tuple in native iOS automotive palette.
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

/// Native iOS surface, vibrancy, and typography tokens for TEMPO.
@immutable
class GlassThemeTokens extends ThemeExtension<GlassThemeTokens> {
  const GlassThemeTokens({
    required this.isDark,
    required this.bg,
    required this.text,
    required this.sub,
    required this.tert,
    required this.card,
    required this.surface2,
    required this.border,
    required this.track,
    required this.dock,
    required this.indicator,
    required this.sheet,
    required this.blue,
    required this.standbyGlowOpacity,
    required this.activeGlowOpacity,
  });

  final bool isDark;
  final Color bg;
  final Color text;
  final Color sub;
  final Color tert;
  final Color card;
  final Color surface2;
  final Color border;
  final Color track;
  final Color dock;
  final Color indicator;
  final Color sheet;
  final Color blue;
  final double standbyGlowOpacity;
  final double activeGlowOpacity;

  static const GlassThemeTokens dark = GlassThemeTokens(
    isDark: true,
    bg: Color(0xFF000000),
    text: Color(0xFFFFFFFF),
    sub: Color.fromRGBO(235, 235, 245, 0.60),
    tert: Color.fromRGBO(235, 235, 245, 0.34),
    card: Color(0xFF161618),
    surface2: Color(0xFF242428),
    border: Color.fromRGBO(255, 255, 255, 0.10),
    track: Color.fromRGBO(255, 255, 255, 0.10),
    dock: Color.fromRGBO(28, 28, 30, 0.86),
    indicator: Color.fromRGBO(255, 255, 255, 0.12),
    sheet: Color.fromRGBO(28, 28, 30, 0.94),
    blue: Color(0xFF0A84FF),
    standbyGlowOpacity: 0.14,
    activeGlowOpacity: 0.24,
  );

  static const GlassThemeTokens light = GlassThemeTokens(
    isDark: false,
    bg: Color(0xFFF2F2F7),
    text: Color(0xFF000000),
    sub: Color.fromRGBO(60, 60, 67, 0.62),
    tert: Color.fromRGBO(60, 60, 67, 0.36),
    card: Color(0xFFFFFFFF),
    surface2: Color(0xFFE5E5EA),
    border: Color.fromRGBO(60, 60, 67, 0.11),
    track: Color.fromRGBO(60, 60, 67, 0.10),
    dock: Color.fromRGBO(255, 255, 255, 0.88),
    indicator: Color.fromRGBO(0, 0, 0, 0.07),
    sheet: Color.fromRGBO(255, 255, 255, 0.96),
    blue: Color(0xFF007AFF),
    standbyGlowOpacity: 0.10,
    activeGlowOpacity: 0.18,
  );

  static const Color motorwayGreen = Color(0xFF0F8A4B);
  static const Color expresswayBlue = Color(0xFF1D5FD0);
  static const Color signRed = Color(0xFFE11D2E);
  static const Color signInk = Color(0xFF111111);
  static const Color safeGreen = Color(0xFF30D158);
  static const Color warnAmber = Color(0xFFFF9F0A);
  static const Color overRed = Color(0xFFFF453A);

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
          base: isDark ? safeGreen : const Color(0xFF248A3D),
          text: isDark ? safeGreen : const Color(0xFF248A3D),
          soft: const Color.fromRGBO(48, 209, 88, 0.14),
          line: const Color.fromRGBO(48, 209, 88, 0.36),
        );
      case SpeedStatus.warn:
        return SemanticPalette(
          base: isDark ? warnAmber : const Color(0xFFC96A00),
          text: isDark ? warnAmber : const Color(0xFFC96A00),
          soft: const Color.fromRGBO(255, 159, 10, 0.15),
          line: const Color.fromRGBO(255, 159, 10, 0.40),
        );
      case SpeedStatus.over:
        return SemanticPalette(
          base: isDark ? overRed : const Color(0xFFD70015),
          text: isDark ? overRed : const Color(0xFFD70015),
          soft: const Color.fromRGBO(255, 69, 58, 0.15),
          line: const Color.fromRGBO(255, 69, 58, 0.45),
        );
      case SpeedStatus.idle:
        return SemanticPalette(
          base: blue,
          text: text,
          soft: Colors.transparent,
          line: Colors.transparent,
        );
    }
  }

  static Color highwayBadgeColor(String highway) {
    return highway.toUpperCase().startsWith('H')
        ? expresswayBlue
        : motorwayGreen;
  }

  @override
  GlassThemeTokens copyWith({
    bool? isDark,
    Color? bg,
    Color? text,
    Color? sub,
    Color? tert,
    Color? card,
    Color? surface2,
    Color? border,
    Color? track,
    Color? dock,
    Color? indicator,
    Color? sheet,
    Color? blue,
    double? standbyGlowOpacity,
    double? activeGlowOpacity,
  }) {
    return GlassThemeTokens(
      isDark: isDark ?? this.isDark,
      bg: bg ?? this.bg,
      text: text ?? this.text,
      sub: sub ?? this.sub,
      tert: tert ?? this.tert,
      card: card ?? this.card,
      surface2: surface2 ?? this.surface2,
      border: border ?? this.border,
      track: track ?? this.track,
      dock: dock ?? this.dock,
      indicator: indicator ?? this.indicator,
      sheet: sheet ?? this.sheet,
      blue: blue ?? this.blue,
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
      tert: Color.lerp(tert, other.tert, t)!,
      card: Color.lerp(card, other.card, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      border: Color.lerp(border, other.border, t)!,
      track: Color.lerp(track, other.track, t)!,
      dock: Color.lerp(dock, other.dock, t)!,
      indicator: Color.lerp(indicator, other.indicator, t)!,
      sheet: Color.lerp(sheet, other.sheet, t)!,
      blue: Color.lerp(blue, other.blue, t)!,
      standbyGlowOpacity:
          lerpDouble(standbyGlowOpacity, other.standbyGlowOpacity, t)!,
      activeGlowOpacity:
          lerpDouble(activeGlowOpacity, other.activeGlowOpacity, t)!,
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
        fontSize: 82,
        fontWeight: FontWeight.w700,
        height: 1.0,
        letterSpacing: -3.4,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle heroLabel(Color color) => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
        color: color,
      );

  static TextStyle sheetFinalNumber(Color color) => TextStyle(
        fontSize: 58,
        fontWeight: FontWeight.w700,
        height: 1.0,
        letterSpacing: -2.4,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle screenTitle(Color color) => TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: color,
      );

  static TextStyle metricValue(Color color) => TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle approachValue(Color color) => TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle kpiValue(Color color) => TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: color,
        fontFeatures: tabular,
      );

  static TextStyle historyAvg(Color color) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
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
      seedColor: tokens.blue,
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
