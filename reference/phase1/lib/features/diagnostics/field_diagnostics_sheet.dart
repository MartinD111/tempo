import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../../data/services/car_display_bridge.dart';
import '../../data/services/field_logger.dart';
import '../drive/state/drive_controller.dart';

/// Release-safe hidden diagnostic console & Demo/GPX drive panel.
///
/// Accessible in BOTH release and debug builds via a long-press on the top-bar
/// GPS pill (vital on iOS release builds where `debugPrint` is invisible even
/// in Console.app over USB).
class FieldDiagnosticsSheet extends ConsumerStatefulWidget {
  const FieldDiagnosticsSheet({
    super.key,
    this.initialTab = 0,
  });

  final int initialTab;

  static Future<void> show(BuildContext context, {int initialTab = 0}) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext _) =>
          FieldDiagnosticsSheet(initialTab: initialTab),
    );
  }

  @override
  ConsumerState<FieldDiagnosticsSheet> createState() =>
      _FieldDiagnosticsSheetState();
}

class _FieldDiagnosticsSheetState extends ConsumerState<FieldDiagnosticsSheet> {
  late int _tabIndex;
  double _sliderSpeed = 112.0;
  String _selectedSectionId = 'a1-podmilj-locica-mb';
  bool _copiedBanner = false;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    _sliderSpeed = ref.read(driveControllerProvider.notifier).simulationSpeedKmh;
  }

  Future<void> _copyLogs() async {
    final text = ref.read(fieldLoggerProvider).exportAsText();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedBanner = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copiedBanner = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final driveState = ref.watch(driveControllerProvider);
    final controller = ref.read(driveControllerProvider.notifier);
    final logger = ref.watch(fieldLoggerProvider);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + bottomInset),
      child: GlassSurface(
        borderRadius: 28,
        blurSigma: 28,
        color: glass.sheet,
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: SingleChildScrollView(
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
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'TERENSKA DIAGNOSTIKA · TEMPO',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.heroLabel(glass.sub),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Dnevnik dogodkov in Demo / GPX',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: glass.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SpringPress(
                      onTap: () {
                        controller.stopManualDrive();
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: glass.card,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: glass.border),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Ustavi',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: glass.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Two-tab switcher: Dnevnik | Demo / GPX
                Container(
                  height: 40,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: glass.card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: glass.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      _SegmentPill(
                        label: 'Dnevnik (${logger.entries.length})',
                        selected: _tabIndex == 0,
                        onTap: () => setState(() => _tabIndex = 0),
                      ),
                      _SegmentPill(
                        label: 'Demo / GPX vožnja',
                        selected: _tabIndex == 1,
                        onTap: () => setState(() => _tabIndex = 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_tabIndex == 0)
                  _FieldLogTab(
                    logger: logger,
                    driveStateLabel:
                        'manual=${driveState.manualDriveActive} · perm=${driveState.permissionOutcome.name} · gps=${driveState.gpsState.name} · phase=${driveState.phase.name}',
                    copiedBanner: _copiedBanner,
                    onCopy: _copyLogs,
                    onClear: () {
                      logger.clear();
                      setState(() {});
                    },
                  )
                else
                  _DemoDriveTab(
                    selectedSectionId: _selectedSectionId,
                    sliderSpeed: _sliderSpeed,
                    onSelectSection: (String id, double defaultSpeed) {
                      setState(() {
                        _selectedSectionId = id;
                        _sliderSpeed = defaultSpeed;
                      });
                      controller.setSimulationSpeed(defaultSpeed);
                    },
                    onSpeedChanged: (double value) {
                      setState(() => _sliderSpeed = value);
                      controller.setSimulationSpeed(value);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLogTab extends StatelessWidget {
  const _FieldLogTab({
    required this.logger,
    required this.driveStateLabel,
    required this.copiedBanner,
    required this.onCopy,
    required this.onClear,
  });

  final FieldLogger logger;
  final String driveStateLabel;
  final bool copiedBanner;
  final VoidCallback onCopy;
  final VoidCallback onClear;

  Color _tagColor(String tag, GlassThemeTokens glass) {
    if (tag.contains('ERR') || tag.contains('WATCHDOG')) {
      return GlassThemeTokens.overRed;
    }
    if (tag.contains('TUNNEL') || tag.contains('PERMISSION')) {
      return GlassThemeTokens.warnAmber;
    }
    if (tag == 'ENTER' || tag == 'EXIT' || tag == 'GPS_RECOVER') {
      return GlassThemeTokens.safeGreen;
    }
    return glass.sub;
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: glass.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: glass.border),
          ),
          child: Text(
            driveStateLabel,
            style: AppTypography.tabularBody(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: glass.sub,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          height: 260,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: glass.isDark
                ? const Color(0xFF040608)
                : const Color(0xFFE5E9F0),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: glass.border),
          ),
          child: StreamBuilder<List<FieldLogEntry>>(
            stream: logger.stream,
            initialData: logger.entries,
            builder: (
              BuildContext context,
              AsyncSnapshot<List<FieldLogEntry>> snap,
            ) {
              final items = snap.data ?? const <FieldLogEntry>[];
              if (items.isEmpty) {
                return Center(
                  child: Text(
                    'Ni zabeleženih dogodkov.',
                    style: TextStyle(fontSize: 12, color: glass.sub),
                  ),
                );
              }
              final reversed = items.reversed.toList(growable: false);
              return ListView.separated(
                itemCount: reversed.length,
                separatorBuilder: (BuildContext _, int _) => Divider(
                  height: 10,
                  color: glass.border,
                ),
                itemBuilder: (BuildContext _, int index) {
                  final entry = reversed[index];
                  final tagColor = _tagColor(entry.tag, glass);
                  final hh = entry.timestamp.hour.toString().padLeft(2, '0');
                  final mm = entry.timestamp.minute.toString().padLeft(2, '0');
                  final ss = entry.timestamp.second.toString().padLeft(2, '0');
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$hh:$mm:$ss',
                        style: AppTypography.tabularBody(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: glass.sub,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: tagColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          entry.tag,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: tagColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry.message,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.3,
                            color: glass.text,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: SpringPress(
                onTap: onCopy,
                child: Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: glass.text,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    copiedBanner ? 'Kopirano v odložišče!' : 'Kopiraj dnevnik',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: glass.bg,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SpringPress(
              onTap: onClear,
              child: Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: glass.card,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: glass.border),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Počisti',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: glass.sub,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DemoDriveTab extends ConsumerWidget {
  const _DemoDriveTab({
    required this.selectedSectionId,
    required this.sliderSpeed,
    required this.onSelectSection,
    required this.onSpeedChanged,
  });

  final String selectedSectionId;
  final double sliderSpeed;
  final void Function(String sectionId, double defaultSpeed) onSelectSection;
  final ValueChanged<double> onSpeedChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final glass = context.glass;
    final driveState = ref.watch(driveControllerProvider);
    final controller = ref.read(driveControllerProvider.notifier);
    final carPayload = CarDisplayBridge.buildPayload(driveState);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Takojšnji preklop stanja',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: glass.sub,
          ),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 3.1,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: <Widget>[
            _PresetChip(
              label: 'Pripravljenost',
              onTap: () {
                controller.applyDebugPreset(DebugPreset.standby);
                Navigator.of(context).pop();
              },
            ),
            _PresetChip(
              label: 'Aktivno – Varno',
              onTap: () {
                controller.applyDebugPreset(DebugPreset.activeSafe);
                Navigator.of(context).pop();
              },
            ),
            _PresetChip(
              label: 'Aktivno – Prehitro',
              onTap: () {
                controller.applyDebugPreset(DebugPreset.activeOver);
                Navigator.of(context).pop();
              },
            ),
            _PresetChip(
              label: 'Zaključeno',
              onTap: () {
                controller.applyDebugPreset(DebugPreset.completed);
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: glass.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: glass.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Izberi slovenski odsek za demo vožnjo',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: glass.sub,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _SectionChoicePill(
                      label: 'A1 Trojane (100)',
                      selected: selectedSectionId == 'a1-podmilj-locica-mb',
                      onTap: () =>
                          onSelectSection('a1-podmilj-locica-mb', 108.0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SectionChoicePill(
                      label: 'A1 Logatec (130)',
                      selected: selectedSectionId == 'a1-logatec-vrhnika-lj',
                      onTap: () =>
                          onSelectSection('a1-logatec-vrhnika-lj', 132.0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Simulirana hitrost',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: glass.text,
                    ),
                  ),
                  Text(
                    '${sliderSpeed.round()} km/h',
                    style: AppTypography.tabularBody(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: GlassThemeTokens.safeGreen,
                    ),
                  ),
                ],
              ),
              Slider(
                value: sliderSpeed,
                min: 60,
                max: 180,
                divisions: 24,
                activeColor: GlassThemeTokens.safeGreen,
                onChanged: onSpeedChanged,
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SpringPress(
                      onTap: () {
                        controller.startSectionSimulation(
                          sectionId: selectedSectionId,
                          speedKmh: sliderSpeed,
                        );
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: glass.text,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          controller.isSimulationRunning
                              ? 'Ponovno zaženi'
                              : 'Zaženi demo vožnjo',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: glass.bg,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SpringPress(
                      onTap: () {
                        controller.simulateTunnelDropout(seconds: 10);
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: glass.semantic(SpeedStatus.warn).soft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: glass.semantic(SpeedStatus.warn).line,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Tunel (10 s)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: glass.semantic(SpeedStatus.warn).text,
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
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: glass.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: glass.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    LucideIcons.car,
                    size: 15,
                    color: glass.sub,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'CarPlay / Android Auto predogled',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: glass.sub,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${carPayload['sectionHighway']} ${carPayload['sectionName']} · '
                'Povp. ${carPayload['averageSpeedKmh']} / ${carPayload['speedLimitKmh']} km/h',
                style: AppTypography.tabularBody(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: glass.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${carPayload['pacingLabel']}',
                style: TextStyle(
                  fontSize: 12,
                  color: glass.sub,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'GPX za Xcode / Android Emulator: assets/gpx/a1_logatec_vrhnika_130kmh.gpx & a1_podmilj_locica_100kmh.gpx',
                style: TextStyle(
                  fontSize: 10,
                  color: glass.sub.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            color: selected ? glass.text : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? glass.bg : glass.sub,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionChoicePill extends StatelessWidget {
  const _SectionChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final safe = glass.semantic(SpeedStatus.safe);
    return SpringPress(
      onTap: onTap,
      child: Container(
        height: 36,
        decoration: BoxDecoration(
          color: selected ? safe.soft : glass.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? safe.line : glass.border),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? safe.text : glass.text,
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return SpringPress(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: glass.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: glass.border),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: glass.text,
          ),
        ),
      ),
    );
  }
}
