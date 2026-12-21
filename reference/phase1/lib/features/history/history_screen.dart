import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/database/app_database.dart';

/// Native iOS `Zgodovina` tab persisting completed sections locally via Drift SQLite,
/// featuring a divided 3-metric summary strip and InsetGrouped swipe-to-delete list.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final glass = context.glass;
    final historyAsync = ref.watch(historyStreamProvider);
    final repo = ref.read(historyRepositoryProvider);

    return RiseIn(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: historyAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: glass.blue),
          ),
          error: (Object _, StackTrace _) => Center(
            child: Text(
              'Napaka pri branju lokalne zgodovine.',
              style: TextStyle(color: glass.sub),
            ),
          ),
          data: (List<SectionRecord> records) {
            final total = records.length;
            final okCount = records
                .where(
                  (SectionRecord r) =>
                      r.averageSpeedKmh.round() <= r.speedLimitKmh,
                )
                .length;
            final overCount = total - okCount;
            final pctText =
                total > 0 ? '${((okCount / total) * 100).round()} %' : '–';
            final safe = glass.semantic(SpeedStatus.safe);
            final over = glass.semantic(SpeedStatus.over);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Zgodovina',
                              style: AppTypography.screenTitle(glass.text),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: <Widget>[
                                Icon(
                                  LucideIcons.lock,
                                  size: 11.5,
                                  color: glass.sub,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Shranjeno samo v tej napravi',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: glass.sub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      SpringPress(
                        onTap: total == 0
                            ? null
                            : () => _showClearConfirmation(
                                  context,
                                  onConfirm: repo.clearAll,
                                ),
                        semanticLabel: 'Počisti vso zgodovino',
                        child: Opacity(
                          opacity: total == 0 ? 0.38 : 1.0,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              'Počisti vse',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: over.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Compact 3-metric divided summary strip
                Container(
                  decoration: BoxDecoration(
                    color: glass.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: glass.border, width: 0.75),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _SummaryMetric(
                            value: '$total',
                            label: 'Odseki',
                            color: glass.text,
                          ),
                        ),
                        VerticalDivider(
                          width: 0.5,
                          thickness: 0.5,
                          color: glass.border,
                        ),
                        Expanded(
                          child: _SummaryMetric(
                            value: pctText,
                            label: 'V omejitvi',
                            color: safe.text,
                          ),
                        ),
                        VerticalDivider(
                          width: 0.5,
                          thickness: 0.5,
                          color: glass.border,
                        ),
                        Expanded(
                          child: _SummaryMetric(
                            value: '$overCount',
                            label: 'Nad mejo',
                            color: over.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: records.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                LucideIcons.clock,
                                size: 32,
                                color: glass.tert,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Zgodovina je prazna',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: glass.text,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Prevoženi odseki se shranijo samo v tej napravi.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: glass.sub,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 16),
                          children: <Widget>[
                            Container(
                              decoration: BoxDecoration(
                                color: glass.card,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: glass.border,
                                  width: 0.75,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: List<Widget>.generate(
                                  records.length,
                                  (int idx) {
                                    final item = records[idx];
                                    return Column(
                                      children: <Widget>[
                                        if (idx > 0)
                                          Divider(
                                            height: 0.5,
                                            thickness: 0.5,
                                            indent: 54,
                                            color: glass.border,
                                          ),
                                        Dismissible(
                                          key: ValueKey<int>(item.id),
                                          direction:
                                              DismissDirection.endToStart,
                                          onDismissed: (_) =>
                                              repo.deleteById(item.id),
                                          background: Container(
                                            alignment: Alignment.centerRight,
                                            padding: const EdgeInsets.only(
                                              right: 20,
                                            ),
                                            color: over.base,
                                            child: const Icon(
                                              LucideIcons.trash2,
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                          ),
                                          child: _HistoryRow(record: item),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showClearConfirmation(
    BuildContext context, {
    required Future<void> Function() onConfirm,
  }) {
    final glass = context.glass;
    final overSem = glass.semantic(SpeedStatus.over);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottomInset),
          child: GlassSurface(
            borderRadius: 28,
            blurSigma: 28,
            color: glass.sheet,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: glass.tert,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Počisti vso zgodovino?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Vsi lokalno shranjeni odseki bodo trajno izbrisani iz te naprave.',
                  style: TextStyle(fontSize: 13, color: glass.sub),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: SpringPress(
                        onTap: () => Navigator.of(sheetContext).pop(),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: glass.surface2,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Prekliči',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: glass.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SpringPress(
                        onTap: () async {
                          Navigator.of(sheetContext).pop();
                          await onConfirm();
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: overSem.base,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Počisti vse',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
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
      },
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(value, style: AppTypography.kpiValue(color)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: glass.sub,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.record});

  final SectionRecord record;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final avgRounded = record.averageSpeedKmh.round();
    final ok = avgRounded <= record.speedLimitKmh;
    final sem = glass.semantic(ok ? SpeedStatus.safe : SpeedStatus.over);
    final when = SlovenianFormatters.historyTimestamp(record.completedAt);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          HighwayBadge(
            highway: record.highway,
            height: 24,
            fontSize: 11,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  record.sectionName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  when,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: glass.sub,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(
                      text: '$avgRounded',
                      style: AppTypography.historyAvg(sem.text),
                    ),
                    TextSpan(
                      text: ' / ${record.speedLimitKmh}',
                      style: AppTypography.tabularBody(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: glass.sub,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 1),
              Text(
                ok ? 'V omejitvi' : 'Prekoračitev',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: sem.text,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
