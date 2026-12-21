import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Spring-physics press scale widget (0.95 on tap down, overshoot spring release).
class SpringPress extends StatefulWidget {
  const SpringPress({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.95,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final String? semanticLabel;

  @override
  State<SpringPress> createState() => _SpringPressState();
}

class _SpringPressState extends State<SpringPress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const SpringDescription _releaseSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 22.0,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target;
      return;
    }
    final simulation = SpringSimulation(
      _releaseSpring,
      _controller.value,
      target,
      0.0,
    );
    _controller.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _animateTo(widget.pressedScale),
      onTapUp: (_) => _animateTo(1.0),
      onTapCancel: () => _animateTo(1.0),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return Transform.scale(
            scale: _controller.value.clamp(0.88, 1.06),
            child: child,
          );
        },
        child: widget.child,
      ),
    );

    if (widget.semanticLabel != null) {
      content = Semantics(
        button: true,
        label: widget.semanticLabel,
        child: content,
      );
    }
    return content;
  }
}

/// Spring entrance animation matching `.rise` (`translateY 18->0`, `scale 0.97->1`, `600ms`).
class RiseIn extends StatefulWidget {
  const RiseIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 600),
  });

  final Widget child;
  final Duration duration;

  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.34, 1.4, 0.64, 1.0),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final t = _curved.value;
        final opacity = _controller.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, 18.0 * (1.0 - t)),
            child: Transform.scale(
              scale: 0.97 + 0.03 * t,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
