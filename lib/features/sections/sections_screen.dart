import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/models/highway_section.dart';

/// Native iOS `Odseki` tab with Large Title, 3-way iOS Segmented Control,
/// and a clean InsetGrouped list of all 4 official Slovenian DARS sections.
class SectionsScreen extends ConsumerStatefulWidget {
  const SectionsScreen({super.key});

  @override
  ConsumerState<SectionsScreen> createState() => _SectionsScreenState();
}

class _SectionsScreenState extends ConsumerState<SectionsScreen> {
  static const List<String> _filters = <String>['Vsi', 'A1', 'A2'];
  String _selectedFilter = 'Vsi';

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final sectionsAsync = ref.watch(highwaySectionsProvider);

    return RiseIn(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Odseki', style: AppTypography.screenTitle(glass.text)),
                  const SizedBox(height: 2),
                  Text(
                    'Uradna sekcijska merjenja DARS v Sloveniji',
                    style: TextStyle(fontSize: 12.5, color: glass.sub),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Native iOS Segmented Control
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: glass.surface2,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: _filters.map((String filter) {
                  final on = _selectedFilter == filter;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedFilter = filter),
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
                          filter,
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
            Expanded(
              child: sectionsAsync.when(
                data: (List<HighwaySection> all) {
                  final filtered = all
                      .where(
                        (HighwaySection s) =>
                            _selectedFilter == 'Vsi' ||
                            s.highway == _selectedFilter,
                      )
                      .toList(growable: false);

                  return ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 16),
                    children: <Widget>[
                      Container(
                        decoration: BoxDecoration(
                          color: glass.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: glass.border, width: 0.75),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: List<Widget>.generate(
                            filtered.length,
                            (int idx) {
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
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'Vsi štirje odseki delujejo enosmerno. TEMPO samodejno upošteva smer vožnje in deluje izključno v Sloveniji.',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            color: glass.sub,
                          ),
                        ),
                      ),
                    ],
                  );
                },
                loading: () => Center(
                  child: CircularProgressIndicator(color: glass.blue),
                ),
                error: (Object _, StackTrace _) => Center(
                  child: Text(
                    'Napaka pri nalaganju odsekov.',
                    style: TextStyle(color: glass.sub),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.section});

  final HighwaySection section;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          HighwayBadge(
            highway: section.highway,
            height: 26,
            fontSize: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  section.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${section.direction} · ${SlovenianFormatters.km1(section.lengthKm)} km',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabularBody(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: glass.sub,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SpeedLimitSign(
            limitKmh: section.speedLimitKmh,
            diameter: 38,
            borderWidth: 4.5,
            fontSize: 13.5,
          ),
        ],
      ),
    );
  }
}
