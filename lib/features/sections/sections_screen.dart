import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/models/highway_section.dart';

/// `Odseki` tab listing Slovenian highway average-speed sections with highway filters.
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
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Odseki', style: AppTypography.screenTitle(glass.text)),
            const SizedBox(height: 4),
            Text(
              'Sekcijsko merjenje hitrosti na slovenskih avtocestah',
              style: TextStyle(fontSize: 13, color: glass.sub),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((String filter) {
                  final on = _selectedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SpringPress(
                      onTap: () => setState(() => _selectedFilter = filter),
                      semanticLabel: 'Filter $filter',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: on ? glass.text : glass.card,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: glass.border, width: 1),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          filter,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: on ? glass.bg : glass.text,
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

                  return ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: filtered.length,
                    separatorBuilder: (BuildContext _, int _) =>
                        const SizedBox(height: 10),
                    itemBuilder: (BuildContext context, int index) {
                      return _SectionCard(section: filtered[index]);
                    },
                  );
                },
                loading: () => Center(
                  child: CircularProgressIndicator(color: glass.sub),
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final HighwaySection section;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return GlassSurface(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: <Widget>[
            HighwayBadge(
              highway: section.highway,
              height: 30,
              fontSize: 13,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    section.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: glass.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${section.direction} · ${SlovenianFormatters.km1(section.lengthKm)} km',
                    style: AppTypography.tabularBody(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: glass.sub,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SpeedLimitSign(
              limitKmh: section.speedLimitKmh,
              diameter: 44,
              borderWidth: 5,
              fontSize: 14,
            ),
          ],
        ),
      ),
    );
  }
}
