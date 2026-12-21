import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';

/// Theme-aware TEMPO brand mark that smoothly cross-fades between the dark and
/// light logo variants whenever the app theme changes.
class TempoLogo extends StatelessWidget {
  const TempoLogo({
    super.key,
    this.size = 64,
    this.borderRadius,
    this.showBorder = true,
    this.showGlow = false,
  });

  final double size;
  final double? borderRadius;
  final bool showBorder;
  final bool showGlow;

  static const String darkAsset = 'assets/images/tempo_logo_dark.png';
  static const String lightAsset = 'assets/images/tempo_logo_light.png';

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final isDark = glass.isDark;
    final radius = borderRadius ?? (size * 0.24);
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    final duration = disableMotion
        ? Duration.zero
        : const Duration(milliseconds: 340);

    final Widget logoTile = AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: isDark ? const Color(0xFF0B0E12) : const Color(0xFFF4F6FA),
        border: showBorder
            ? Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.08),
                width: 0.9,
              )
            : null,
        boxShadow: showGlow
            ? <BoxShadow>[
                BoxShadow(
                  color: const Color(
                    0xFF28B862,
                  ).withValues(alpha: isDark ? 0.24 : 0.16),
                  blurRadius: size * 0.36,
                  offset: Offset(-size * 0.08, -size * 0.04),
                ),
                BoxShadow(
                  color: const Color(
                    0xFF0A84FF,
                  ).withValues(alpha: isDark ? 0.24 : 0.16),
                  blurRadius: size * 0.36,
                  offset: Offset(size * 0.08, size * 0.04),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                  blurRadius: size * 0.22,
                  offset: Offset(0, size * 0.10),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedCrossFade(
        duration: duration,
        crossFadeState: isDark
            ? CrossFadeState.showFirst
            : CrossFadeState.showSecond,
        layoutBuilder:
            (
              Widget topChild,
              Key topChildKey,
              Widget bottomChild,
              Key bottomChildKey,
            ) {
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Positioned.fill(key: bottomChildKey, child: bottomChild),
                  Positioned.fill(key: topChildKey, child: topChild),
                ],
              );
            },
        firstChild: _buildImage(darkAsset, glass),
        secondChild: _buildImage(lightAsset, glass),
      ),
    );

    return Semantics(image: true, label: 'Tempo', child: logoTile);
  }

  Widget _buildImage(String assetPath, GlassThemeTokens glass) {
    return Image.asset(
      assetPath,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
      errorBuilder: (BuildContext _, Object _, StackTrace? _) {
        return Center(
          child: Icon(
            LucideIcons.gauge,
            size: size * 0.48,
            color: glass.semantic(SpeedStatus.safe).base,
          ),
        );
      },
    );
  }
}
