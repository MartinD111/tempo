import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/spring_press.dart';

/// Native iOS floating translucent 4-tab bar (`Vožnja`, `Odseki`, `Zgodovina`, `Nastavitve`)
/// with crisp Lucide icons and spring-animated sliding capsule indicator.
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
        (label: 'Vožnja', icon: LucideIcons.navigation2),
        (label: 'Odseki', icon: LucideIcons.route),
        (label: 'Zgodovina', icon: LucideIcons.clock),
        (label: 'Nastavitve', icon: LucideIcons.slidersHorizontal),
      ];

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassSurface(
        height: 62,
        borderRadius: 31,
        blurSigma: 26,
        color: glass.dock,
        padding: const EdgeInsets.all(4),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.22),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final itemWidth = constraints.maxWidth / _items.length;
            return Stack(
              children: <Widget>[
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 420),
                  curve: const Cubic(0.32, 0.72, 0.0, 1.0),
                  top: 0,
                  bottom: 0,
                  left: itemWidth * activeIndex,
                  width: itemWidth,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    decoration: BoxDecoration(
                      color: glass.indicator,
                      borderRadius: BorderRadius.circular(27),
                    ),
                  ),
                ),
                Row(
                  children: List<Widget>.generate(_items.length, (int i) {
                    final item = _items[i];
                    final label =
                        Localizations.localeOf(context).languageCode == 'sl'
                        ? item.label
                        : const ['Drive', 'Sections', 'History', 'Settings'][i];
                    final selected = i == activeIndex;
                    final fg = selected ? glass.blue : glass.sub;
                    return Expanded(
                      child: Tooltip(
                        message: label,
                        child: SpringPress(
                          onTap: () => onSelect(i),
                          semanticLabel: label,
                          child: SizedBox(
                            height: 54,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(item.icon, size: 19, color: fg),
                                const SizedBox(height: 3),
                                Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    letterSpacing: -0.1,
                                    color: fg,
                                  ),
                                ),
                              ],
                            ),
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
