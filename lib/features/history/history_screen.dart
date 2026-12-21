import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/database/app_database.dart';

/// `Zgodovina` tab persisting all completed sections locally via Drift SQLite,
/// supporting swipe-to-delete, single delete button, and confirmation sheet for `Počisti vse`.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final glass = context.glass;
    final historyAsync = ref.watch(historyStreamProvider);
    final repo = ref.read(historyRepositoryProvider);

    return RiseIn(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: historyAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: glass.sub),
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
                  (SectionRecord r) => r.averageSpeedKmh.round() <= r.speedLimitKmh,
                )
                .length;
            final overCount = total - okCount;
            final pctText =
                total > 0 ? '${((okCount / total) * 100).round()} %' : '–';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Header + Clear all button
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                          const SizedBox(height: 8),
                          GlassSurface(
                            height: 26,
                            borderRadius: 999,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 12,
                                  color: glass.sub,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Shranjeno samo v tej napravi',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: glass.sub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    SpringPress(
                      onTap: total == 0
                          ? null
                          : () => _showClearConfirmation(
                                context,
                                onConfirm: repo.clearAll,
                              ),
                      semanticLabel: 'Počisti vso zgodovino',
                      child: Opacity(
                        opacity: total == 0 ? 0.45 : 1.0,
                        child: GlassSurface(
                          height: 44,
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: glass.text,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Počisti vse',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: glass.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // 3 KPI summary cards
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _KpiCard(
                        value: '$total',
                        label: 'Skupaj odsekov',
                        valueColor: glass.text,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KpiCard(
                        value: pctText,
                        label: 'V okviru omejitve',
                        valueColor: glass.semantic(SpeedStatus.safe).text,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KpiCard(
                        value: '$overCount',
                        label: 'Prekoračitve',
                        valueColor: glass.semantic(SpeedStatus.over).text,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Empty state or scrollable swipe-to-delete list
                Expanded(
                  child: records.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                'Zgodovina je prazna',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: glass.text,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Prevoženi odseki se shranijo samo v tej napravi.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: glass.sub,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 16),
                          itemCount: records.length,
                          separatorBuilder: (BuildContext _, int _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (BuildContext context, int index) {
                            final item = records[index];
                            return Dismissible(
                              key: ValueKey<int>(item.id),
                              direction: DismissDirection.endToStart,
                              onDismissed: (_) => repo.deleteById(item.id),
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                decoration: BoxDecoration(
                                  color: glass.semantic(SpeedStatus.over).soft,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color:
                                        glass.semantic(SpeedStatus.over).line,
                                  ),
                                ),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  color: glass.semantic(SpeedStatus.over).text,
                                ),
                              ),
                              child: _HistoryRowCard(
                                record: item,
                                onDelete: () => repo.deleteById(item.id),
                              ),
                            );
                          },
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
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: glass.track,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Počisti vso zgodovino?',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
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
                            color: glass.card,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: glass.border),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Prekliči',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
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
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Počisti vse',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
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

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return GlassSurface(
      borderRadius: 18,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(value, style: AppTypography.kpiValue(valueColor)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: glass.sub,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRowCard extends StatelessWidget {
  const _HistoryRowCard({
    required this.record,
    required this.onDelete,
  });

  final SectionRecord record;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final avgRounded = record.averageSpeedKmh.round();
    final ok = avgRounded <= record.speedLimitKmh;
    final sem = glass.semantic(ok ? SpeedStatus.safe : SpeedStatus.over);
    final when = SlovenianFormatters.historyTimestamp(record.completedAt);

    return GlassSurface(
      borderRadius: 22,
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: <Widget>[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sem.base,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    '${record.highway} ${record.sectionName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: glass.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(
                      style: AppTypography.tabularBody(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: glass.sub,
                      ),
                      children: <InlineSpan>[
                        TextSpan(text: '$when · '),
                        TextSpan(
                          text: ok ? 'V okviru omejitve' : 'Prekoračitev',
                          style: TextStyle(
                            color: sem.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  '$avgRounded',
                  style: AppTypography.historyAvg(sem.text),
                ),
                Text(
                  'od ${record.speedLimitKmh} km/h',
                  style: AppTypography.tabularBody(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: glass.sub,
                  ),
                ),
              ],
            ),
            SpringPress(
              onTap: onDelete,
              semanticLabel: 'Izbriši vnos ${record.sectionName}',
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: glass.sub,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
