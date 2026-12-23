import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/drive_history.dart';
import '../../domain/section_engine.dart';
import '../strings.dart';

/// Local drive history screen backed by [DriveHistoryStore] (`SharedPreferences`).
/// All completed section records stay strictly on this device.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.store});

  final DriveHistoryStore store;

  String _formatTimestamp(BuildContext context, DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final diffDays = today.difference(target).inDays;
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    final time = '$hh:$mm';
    final isSl = Localizations.localeOf(context).languageCode == 'sl';
    if (diffDays == 0) return isSl ? 'Danes, $time' : 'Today, $time';
    if (diffDays == 1) return isSl ? 'Včeraj, $time' : 'Yesterday, $time';
    return '${dateTime.day}. ${dateTime.month}., $time';
  }

  Future<void> _confirmClear(BuildContext context) async {
    final glass = context.glass;
    final t = context.words;
    final over = glass.semantic(SpeedStatus.over);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    await showModalBottomSheet<void>(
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
                  t('Počisti vso zgodovino?', 'Clear all history?'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t(
                    'Vsi lokalno shranjeni odseki bodo trajno izbrisani iz te naprave.',
                    'All locally stored sections will be permanently removed from this device.',
                  ),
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
                            t('Prekliči', 'Cancel'),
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
                          await store.clearAll();
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: over.base,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            t('Počisti vse', 'Clear all'),
                            style: const TextStyle(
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

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final safe = glass.semantic(SpeedStatus.safe);
    final over = glass.semantic(SpeedStatus.over);

    return ListenableBuilder(
      listenable: store,
      builder: (BuildContext context, Widget? _) {
        final records = store.records;
        final total = store.total;
        final pct = store.compliancePercent;
        final pctText = pct != null ? '$pct %' : '–';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      Icon(LucideIcons.lock, size: 12.5, color: glass.sub),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          t(
                            'Shranjeno lokalno na tej napravi',
                            'Stored locally on this device',
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: glass.sub,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SpringPress(
                  onTap: total == 0 ? null : () => _confirmClear(context),
                  semanticLabel: t('Počisti vso zgodovino', 'Clear all history'),
                  child: Opacity(
                    opacity: total == 0 ? 0.38 : 1.0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Text(
                        t('Počisti vse', 'Clear all'),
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
            const SizedBox(height: 14),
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
                        label: t('Odseki', 'Sections'),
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
                        label: t('V omejitvi', 'Within limit'),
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
                        value: '${store.overLimitCount}',
                        label: t('Nad mejo', 'Over limit'),
                        color: over.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (records.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: glass.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: glass.border, width: 0.75),
                ),
                child: Column(
                  children: <Widget>[
                    Icon(LucideIcons.clock, size: 34, color: glass.sub),
                    const SizedBox(height: 12),
                    Text(
                      t('Zgodovina je prazna', 'History is empty'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: glass.text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t(
                        'Prevoženi odseki se samodejno shranijo lokalno na tej napravi.',
                        'Completed sections are automatically saved locally on this device.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: glass.sub,
                      ),
                    ),
                  ],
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
                  children: List<Widget>.generate(records.length, (int idx) {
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
                          key: ValueKey<String>(item.id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => store.deleteById(item.id),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: over.base,
                            child: const Icon(
                              LucideIcons.trash2,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                          child: _HistoryRow(
                            record: item,
                            timestampLabel: _formatTimestamp(
                              context,
                              item.completedAt,
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
          ],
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
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(value, style: AppTypography.kpiValue(color)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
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
  const _HistoryRow({required this.record, required this.timestampLabel});

  final DriveHistoryRecord record;
  final String timestampLabel;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final avgRounded = roundKmh(record.averageSpeedKmh);
    final ok = record.isWithinLimit;
    final sem = glass.semantic(ok ? SpeedStatus.safe : SpeedStatus.over);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          HighwayBadge(
            highway: record.highway.isEmpty ? 'A1' : record.highway,
            height: 24,
            fontSize: 11,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  record.sectionName.isEmpty
                      ? record.sectionId
                      : record.sectionName,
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
                  timestampLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: glass.sub),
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
                ok
                    ? t('V omejitvi', 'Within limit')
                    : t('Prekoračitev', 'Over limit'),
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
