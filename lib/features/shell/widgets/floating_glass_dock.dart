import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/spring_press.dart';

/// Floating liquid-glass bottom navigation dock (`Vožnja`, `Odseki`, `Zgodovina`)
/// with spring-animated sliding pill indicator.
class FloatingGlassDock extends StatelessWidget {
  const FloatingGlassDock({
    super.key,
    required this.activeIndex,
    required this.onSelect,
  });

  final int activeIndex;
  final ValueChanged<int> onSelect;

  static const List<({String label, IconData icon})> _items =
      <({String label, IconData icon})>[
    (label: 'Vožnja', icon: Icons.speed_rounded),
    (label: 'Odseki', icon: Icons.route_rounded),
    (label: 'Zgodovina', icon: Icons.schedule_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: GlassSurface(
        height: 64,
        borderRadius: 999,
        blurSigma: 24,
        color: glass.dock,
        padding: const EdgeInsets.all(6),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.25),
            blurRadius: 32,
            offset: Offset(0, 12),
          ),
        ],
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final itemWidth = constraints.maxWidth / _items.length;
            return Stack(
              children: <Widget>[
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 550),
                  curve: const Cubic(0.34, 1.45, 0.64, 1.0),
                  top: 0,
                  bottom: 0,
                  left: itemWidth * activeIndex,
                  width: itemWidth,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    decoration: BoxDecoration(
                      color: glass.indicator,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: List<Widget>.generate(_items.length, (int i) {
                    final item = _items[i];
                    final selected = i == activeIndex;
                    final fg = selected ? glass.text : glass.sub;
                    return Expanded(
                      child: SpringPress(
                        onTap: () => onSelect(i),
                        semanticLabel: item.label,
                        child: SizedBox(
                          height: 52,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                child: Icon(
                                  item.icon,
                                  key: ValueKey<bool>(selected),
                                  size: 20,
                                  color: fg,
                                ),
                              ),
                              const SizedBox(height: 3),
                              AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 300),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                                child: Text(item.label),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
