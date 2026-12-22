import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../domain/section_engine.dart';
import '../strings.dart';

/// Displays the official Slovenian DARS average-speed sections (`A1` & `A2`)
/// with a segmented filter, plus a slot for the fictional demo card.
class SectionsScreen extends StatefulWidget {
  const SectionsScreen({
    super.key,
    required this.sections,
    required this.demoCard,
  });

  final List<RoadSection> sections;
  final Widget demoCard;

  @override
  State<SectionsScreen> createState() => _SectionsScreenState();
}

class _SectionsScreenState extends State<SectionsScreen> {
  String _selectedFilter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final filters = <({String key, String label})>[
      (key: 'ALL', label: t('Vsi', 'All')),
      (key: 'A1', label: 'A1'),
      (key: 'A2', label: 'A2'),
    ];
    final filtered = widget.sections
        .where(
          (RoadSection s) =>
              _selectedFilter == 'ALL' || s.highway == _selectedFilter,
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          t(
            'Uradna sekcijska merjenja DARS v Sloveniji',
            'Official DARS average-speed sections in Slovenia',
          ),
          style: TextStyle(fontSize: 13, color: glass.sub),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            color: glass.surface2,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: filters.map((({String key, String label}) f) {
              final on = _selectedFilter == f.key;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _selectedFilter = f.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: const Cubic(0.32, 0.72, 0.0, 1.0),
                    height: 32,
                    decoration: BoxDecoration(
                      color: on ? glass.card : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: on
                          ? const <BoxShadow>[
                              BoxShadow(
                                color: Color.fromRGBO(0, 0, 0, 0.14),
                                blurRadius: 4,
                                offset: Offset(0, 1),
                              ),
                            ]
                          : const <BoxShadow>[],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      f.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: glass.text,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(growable: false),
          ),
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: glass.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: glass.border, width: 0.75),
            ),
            child: Text(
              t('Ni najdenih odsekov.', 'No sections found.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: glass.sub),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: glass.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: glass.border, width: 0.75),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: List<Widget>.generate(filtered.length, (int idx) {
                final sec = filtered[idx];
                return Column(
                  children: <Widget>[
                    if (idx > 0)
                      Divider(
                        height: 0.5,
                        thickness: 0.5,
                        indent: 58,
                        color: glass.border,
                      ),
                    _SectionRow(section: sec),
                  ],
                );
              }),
            ),
          ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            t(
              'Vsi štirje odseki delujejo enosmerno. TEMPO samodejno zazna pravo smer vožnje in uporablja usmerjene GPS portale.',
              'All four sections are one-way. TEMPO automatically matches driving direction using directional GPS portals.',
            ),
            style: TextStyle(fontSize: 11.5, height: 1.4, color: glass.sub),
          ),
        ),
        const SizedBox(height: 16),
        widget.demoCard,
      ],
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.section});

  final RoadSection section;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final km = Localizations.localeOf(context).languageCode == 'sl'
        ? '${SlovenianFormatters.metersToKm1(section.lengthMeters)} km'
        : '${(section.lengthMeters / 1000.0).toStringAsFixed(1)} km';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          HighwayBadge(
            highway: section.highway.isEmpty ? 'A1' : section.highway,
            height: 26,
            fontSize: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  section.name.isEmpty ? section.id : section.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      section.direction.isEmpty
                          ? km
                          : '${section.direction} · $km',
                      style: AppTypography.tabularBody(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: glass.sub,
                      ),
                    ),
                    if (!section.measurementEnabled)
                      Text(
                        t('Merjenje začasno izklopljeno', 'Measurement paused'),
                        style: TextStyle(fontSize: 12, color: glass.sub),
                      ),
                    if (section.hasTunnels)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: glass.surface2,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              LucideIcons.mountain,
                              size: 11,
                              color: glass.sub,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              t('Predori', 'Tunnels'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: glass.sub,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (section.limitKmh != null) ...<Widget>[
            const SizedBox(width: 10),
            SpeedLimitSign(
              limitKmh: section.limitKmh!.round(),
              diameter: 38,
              borderWidth: 4.5,
              fontSize: 13.5,
            ),
          ],
        ],
      ),
    );
  }
}
