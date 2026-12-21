import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/spring_press.dart';
import '../../../data/models/telemetry_fix.dart';

/// Top automotive status bar with:
/// - Live GPS status pill (long-press opens the Release-safe Field Diagnostics
///   & Demo/GPX sheet in BOTH debug and release builds!)
/// - Optional subtle `Test` pill in `kDebugMode`
/// - Settings gear button & spring-animated Light/Dark theme switch
class TopStatusBar extends StatelessWidget {
  const TopStatusBar({
    super.key,
    required this.gpsState,
    required this.isDarkMode,
    required this.onToggleTheme,
    required this.onOpenDiagnostics,
    required this.onOpenSettings,
    this.onOpenDebugDemo,
    this.isDebugOverride = false,
    this.hasErrorHint = false,
  });

  final GpsSignalState gpsState;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenDiagnostics;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenDebugDemo;
  final bool isDebugOverride;
  final bool hasErrorHint;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final (Color dotColor, String label, bool shouldPing) = switch (gpsState) {
      GpsSignalState.locked => (
          GlassThemeTokens.safeGreen,
          'GPS zaklenjen',
          true,
        ),
      GpsSignalState.simulated => (
          GlassThemeTokens.safeGreen,
          'Demo / GPX',
          true,
        ),
      GpsSignalState.tunnel => (
          GlassThemeTokens.warnAmber,
          'Tunel · čakam GPS...',
          true,
        ),
      GpsSignalState.searching => (
          GlassThemeTokens.warnAmber,
          'Iščem GPS...',
          true,
        ),
      GpsSignalState.disabled => hasErrorHint
          ? (GlassThemeTokens.overRed, 'GPS ni na voljo', false)
          : (glass.sub, 'Ročni način', false),
    };

    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Release-safe long-press opens Field Diagnostics & Demo/GPX console
                GestureDetector(
                  onLongPress: onOpenDiagnostics,
                  child: GlassSurface(
                    height: 32,
                    borderRadius: 999,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _GpsPingDot(
                          color: dotColor,
                          animate: shouldPing,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: glass.sub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (kDebugMode && onOpenDebugDemo != null) ...<Widget>[
                  const SizedBox(width: 8),
                  SpringPress(
                    onTap: onOpenDebugDemo,
                    semanticLabel: 'Odpri testno simulacijo',
                    child: GlassSurface(
                      height: 32,
                      borderRadius: 999,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      color: isDebugOverride
                          ? glass.text.withValues(alpha: 0.14)
                          : glass.card,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.tune_rounded,
                            size: 14,
                            color: isDebugOverride ? glass.text : glass.sub,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Test',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isDebugOverride ? glass.text : glass.sub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SpringPress(
                  onTap: onOpenSettings,
                  semanticLabel: 'Odpri nastavitve',
                  child: GlassSurface(
                    width: 34,
                    height: 32,
                    borderRadius: 999,
                    child: Icon(
                      Icons.settings_outlined,
                      size: 16,
                      color: glass.sub,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SpringPress(
                  onTap: onToggleTheme,
                  semanticLabel: isDarkMode
                      ? 'Preklopi na svetlo temo'
                      : 'Preklopi na temno temo',
                  child: SizedBox(
                    width: 64,
                    height: 44,
                    child: Center(
                      child: GlassSurface(
                        width: 60,
                        height: 32,
                        borderRadius: 999,
                        child: Stack(
                          children: <Widget>[
                            AnimatedPositioned(
                              duration: const Duration(milliseconds: 500),
                              curve: const Cubic(0.34, 1.56, 0.64, 1.0),
                              top: 3,
                              left: isDarkMode ? 31 : 3,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: glass.text,
                                ),
                                alignment: Alignment.center,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 260),
                                  child: Icon(
                                    isDarkMode
                                        ? Icons.nightlight_round
                                        : Icons.wb_sunny_rounded,
                                    key: ValueKey<bool>(isDarkMode),
                                    size: 14,
                                    color: glass.bg,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GpsPingDot extends StatefulWidget {
  const _GpsPingDot({required this.color, required this.animate});

  final Color color;
  final bool animate;

  @override
  State<_GpsPingDot> createState() => _GpsPingDotState();
}

class _GpsPingDotState extends State<_GpsPingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    if (widget.animate) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _GpsPingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: 8,
      height: 8,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          if (widget.animate && !disableMotion)
            AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? _) {
                final t = Curves.easeOut.transform(_controller.value);
                final scale = 1.0 + 1.8 * t;
                final opacity = 0.7 * (1.0 - t);
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: opacity * 0.55),
                    ),
                  ),
                );
              },
            ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
            ),
          ),
        ],
      ),
    );
  }
}
