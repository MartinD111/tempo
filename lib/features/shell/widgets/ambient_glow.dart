import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Soft breathing radial ambient orb behind the speedometer ring
/// matching `.breathe` (`5s`, `scale 1.0 -> 1.14`, semantic `c.base` color).
class AmbientGlow extends StatefulWidget {
  const AmbientGlow({super.key, required this.status, required this.isStandby});

  final SpeedStatus status;
  final bool isStandby;

  @override
  State<AmbientGlow> createState() => _AmbientGlowState();
}

class _AmbientGlowState extends State<AmbientGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    );
    _scale = Tween<double>(
      begin: 1.0,
      end: 1.14,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final semantic = glass.semantic(widget.status);
    final opacity = widget.isStandby
        ? glass.standbyGlowOpacity
        : glass.activeGlowOpacity;
    final disableMotion = MediaQuery.disableAnimationsOf(context);

    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: const Alignment(0, -0.35),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 800),
            opacity: opacity,
            child: AnimatedBuilder(
              animation: _scale,
              builder: (BuildContext context, Widget? child) {
                return Transform.scale(
                  scale: disableMotion ? 1.0 : _scale.value,
                  child: child,
                );
              },
              child: TweenAnimationBuilder<Color?>(
                duration: const Duration(milliseconds: 800),
                tween: ColorTween(end: semantic.base),
                builder: (BuildContext context, Color? color, Widget? _) {
                  final glowColor = color ?? semantic.base;
                  return Container(
                    width: 460,
                    height: 380,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          glowColor,
                          glowColor.withValues(alpha: 0.45),
                          glowColor.withValues(alpha: 0.0),
                        ],
                        stops: const <double>[0.0, 0.45, 1.0],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
