import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../diagnostics/field_diagnostics_sheet.dart';
import '../drive/state/drive_controller.dart';
import '../onboarding/location_disclosure_screen.dart';

/// Focused modal sheet explaining the +3–7 % discrepancy between car dashboard
/// speedometers and real GPS speed (prevents "ne dela" user confusion).
Future<void> showSpeedometerCalibrationSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) {
      final glass = sheetContext.glass;
      final safe = glass.semantic(SpeedStatus.safe);
      final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;

      return Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottomInset),
        child: GlassSurface(
          borderRadius: 28,
          blurSigma: 28,
          color: glass.sheet,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
              const SizedBox(height: 14),
              Text(
                'GPS VS. ŠTEVEC V AVTU',
                style: AppTypography.heroLabel(glass.sub),
              ),
              const SizedBox(height: 4),
              Text(
                'Zakaj TEMPO kaže 3–7 % manj kot avto?',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: glass.text,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: glass.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: glass.border),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          Text(
                            'Števec v avtu',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: glass.sub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '130',
                            style: AppTypography.metricValue(glass.sub),
                          ),
                          Text(
                            'km/h',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: glass.sub,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: safe.base,
                      size: 22,
                    ),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          Text(
                            'Pravi GPS (TEMPO)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: safe.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '124',
                            style: AppTypography.metricValue(safe.text),
                          ),
                          Text(
                            'km/h',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: safe.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Po evropski uredbi UNECE R39 avtomobilski merilnik nikoli ne sme kazati manj od dejanske hitrosti, zato proizvajalci namerno dodajo 3–7 % rezerve.\n\n'
                'TEMPO meri dejansko GPS hitrost, končno povprečje na odseku pa izračuna enako kot uradni sistem DARS: uradna dolžina odseka ÷ čas med vstopnim in izstopnim portalom.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: glass.sub,
                ),
              ),
              const SizedBox(height: 16),
              SpringPress(
                onTap: () => Navigator.of(sheetContext).pop(),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: glass.text,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Razumem',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: glass.bg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Phase 1 Settings & Automotive preferences sheet.
class SettingsSheet extends ConsumerStatefulWidget {
  const SettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext _) => const SettingsSheet(),
    );
  }

  @override
  ConsumerState<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends ConsumerState<SettingsSheet> {
  String? _audioTestFeedback;

  Future<void> _runAudioTest() async {
    setState(() => _audioTestFeedback = 'Predvajam glasovno opozorilo...');
    final ok = await ref
        .read(driveControllerProvider.notifier)
        .testVoiceDuckingAlert();
    if (!mounted) return;
    setState(() {
      _audioTestFeedback = ok
          ? 'Opozorilo predvajano (Audio Ducking aktiven)'
          : 'Preizkus zvoka je na voljo na fizični napravi';
    });
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final safe = glass.semantic(SpeedStatus.safe);
    final warn = glass.semantic(SpeedStatus.warn);
    final voiceEnabled = ref.watch(voiceAlertsEnabledProvider);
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
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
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
                          'NASTAVITVE · TEMPO',
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.heroLabel(glass.sub),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Vožnja, zvok in zasebnost',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: glass.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringPress(
                    onTap: () => Navigator.of(context).pop(),
                    semanticLabel: 'Zapri nastavitve',
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: glass.card,
                        border: Border.all(color: glass.border),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: glass.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Tracking Mode (Phase 1 Manual active, Phase 2 Auto roadmap)
              Text(
                'NAČIN SLEDENJA',
                style: AppTypography.heroLabel(glass.sub),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: safe.soft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: safe.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Ročni način',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: glass.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: safe.base,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'AKTIVNO · FAZA 1',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pred vožnjo tapneš »Začni vožnjo«. Sledenje teče zanesljivo v ozadju z dovoljenjem »Med uporabo« (brez potrebe po dovoljenju »Vedno«).',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: glass.sub,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: glass.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: glass.border),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Samodejno prebujanje',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: glass.sub,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Zaznava vožnje + 200 m parkirna ograja. Pride po terenskem testiranju.',
                            style: TextStyle(
                              fontSize: 12,
                              color: glass.sub.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: glass.track,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'FAZA 2',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: glass.sub,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Voice alerts & Audio Ducking
              Text(
                'GLASOVNA OPOZORILA IN CARPLAY',
                style: AppTypography.heroLabel(glass.sub),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: glass.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: glass.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Glasovna opozorila (Audio Ducking)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: glass.text,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Začasno utiša glasbo brez prekinitve Google Maps. Na Apple CarPlay so glasovna opozorila edini kanal med vožnjo.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.38,
                                  color: glass.sub,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: voiceEnabled,
                          activeTrackColor: safe.base,
                          onChanged: (_) => ref
                              .read(voiceAlertsEnabledProvider.notifier)
                              .toggle(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SpringPress(
                      onTap: _runAudioTest,
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: glass.indicator,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: glass.border),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.volume_up_rounded,
                              size: 16,
                              color: glass.text,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                'Preizkusi glasovno opozorilo',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: glass.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_audioTestFeedback != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _audioTestFeedback!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: safe.text,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Speedometer Calibration & Battery Helper
              Text(
                'POMOČ NA CESTI',
                style: AppTypography.heroLabel(glass.sub),
              ),
              const SizedBox(height: 8),
              _SettingsActionTile(
                icon: Icons.speed_rounded,
                accent: safe.base,
                title: 'Zakaj GPS kaže manj kot števec v avtu?',
                subtitle: 'Avto 130 km/h ≈ pravi GPS 124 km/h (+3–7 %)',
                onTap: () {
                  Navigator.of(context).pop();
                  showSpeedometerCalibrationSheet(context);
                },
              ),
              const SizedBox(height: 8),
              _SettingsActionTile(
                icon: Icons.battery_saver_rounded,
                accent: warn.base,
                title: 'Zanesljivost ozadja (Samsung / Xiaomi)',
                subtitle: 'Odpri sistemske nastavitve baterije za TEMPO',
                onTap: () {
                  ref.read(nativeEngineBridgeProvider).openBatterySettings();
                },
              ),
              const SizedBox(height: 8),
              _SettingsActionTile(
                icon: Icons.shield_outlined,
                accent: glass.sub,
                title: 'Razlaga uporabe lokacije in zasebnosti',
                subtitle: '100 % brez strežnikov · samo Slovenija (A1, A2)',
                onTap: () async {
                  Navigator.of(context).pop();
                  final openSettings = await LocationDisclosureScreen.showModal(
                    context,
                    forSettings: true,
                  );
                  if (openSettings) {
                    await ref
                        .read(nativeEngineBridgeProvider)
                        .openAppSettings();
                  }
                },
              ),
              const SizedBox(height: 8),
              _SettingsActionTile(
                icon: Icons.terminal_rounded,
                accent: glass.sub,
                title: 'Terenski dnevnik in Demo / GPX',
                subtitle: 'Dostopno tudi z dolgim pritiskom na GPS oznako',
                onTap: () {
                  Navigator.of(context).pop();
                  FieldDiagnosticsSheet.show(context);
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

class _SettingsActionTile extends StatelessWidget {
  const _SettingsActionTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return SpringPress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: glass.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: glass.border),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: glass.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: glass.sub,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: glass.sub,
            ),
          ],
        ),
      ),
    );
  }
}
