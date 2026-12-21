import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';
import '../diagnostics/field_diagnostics_sheet.dart';
import '../drive/state/drive_controller.dart';
import '../onboarding/location_disclosure_screen.dart';

/// Native iOS modal sheet explaining the +3–7 % discrepancy between car
/// dashboard speedometers and real GPS speed.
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'GPS in števec v avtu',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: glass.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Zakaj GPS kaže 3–7 % manj',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: glass.sub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SpringPress(
                    onTap: () => Navigator.of(sheetContext).pop(),
                    semanticLabel: 'Zapri pojasnilo',
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: glass.surface2,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        LucideIcons.x,
                        size: 15,
                        color: glass.sub,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: glass.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: glass.border, width: 0.75),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          Text(
                            'Števec v avtu',
                            style: TextStyle(
                              fontSize: 11.5,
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
                              color: glass.tert,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      LucideIcons.arrowRight,
                      color: glass.blue,
                      size: 20,
                    ),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          Text(
                            'Pravi GPS',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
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
                              color: glass.sub,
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
                'Avtomobilski števci po evropski uredbi vedno kažejo 3–7 % več od dejanske hitrosti. TEMPO in sistem DARS merita pravo cestno hitrost.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: glass.sub,
                ),
              ),
              const SizedBox(height: 18),
              SpringPress(
                onTap: () => Navigator.of(sheetContext).pop(),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: glass.blue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'Razumem',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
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

/// Simplified native iOS InsetGrouped `Nastavitve` tab (4th tab in the dock).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _audioToast;

  Future<void> _runAudioTest() async {
    setState(() => _audioToast = 'Predvajam glasovno opozorilo...');
    final ok = await ref
        .read(driveControllerProvider.notifier)
        .testVoiceDuckingAlert();
    if (!mounted) return;
    setState(() {
      _audioToast = ok
          ? 'Glasovno opozorilo predvajano (Audio Ducking)'
          : 'Preizkus zvoka deluje na fizični napravi';
    });
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _audioToast = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final safe = glass.semantic(SpeedStatus.safe);
    final warn = glass.semantic(SpeedStatus.warn);
    final voiceEnabled = ref.watch(voiceAlertsEnabledProvider);

    return RiseIn(
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Nastavitve',
              style: AppTypography.screenTitle(glass.text),
            ),
          ),
          if (_audioToast != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: glass.blue.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  Icon(LucideIcons.volume2, size: 15, color: glass.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _audioToast!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: glass.blue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),

          // Group 1: SLEDENJE
          const _GroupHeader('SLEDENJE'),
          _InsetGroup(
            children: <Widget>[
              _SettingsRow(
                icon: LucideIcons.navigation,
                iconBg: safe.base,
                title: 'Ročni način',
                trailing: Icon(
                  LucideIcons.check,
                  size: 18,
                  color: glass.blue,
                ),
              ),
              Opacity(
                opacity: 0.55,
                child: _SettingsRow(
                  icon: LucideIcons.sparkles,
                  iconBg: const Color(0xFF8E8E93),
                  title: 'Samodejni zagon',
                  trailing: Text(
                    'Kmalu',
                    style: TextStyle(
                      fontSize: 13,
                      color: glass.sub,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const _GroupFooter(
            'Ročni način deluje v ozadju z dovoljenjem »Med uporabo«.',
          ),
          const SizedBox(height: 20),

          // Group 2: ZVOK
          const _GroupHeader('ZVOK'),
          _InsetGroup(
            children: <Widget>[
              _SettingsRow(
                icon: LucideIcons.volume2,
                iconBg: glass.blue,
                title: 'Glasovna opozorila',
                trailing: CupertinoSwitch(
                  value: voiceEnabled,
                  activeTrackColor: safe.base,
                  onChanged: (_) =>
                      ref.read(voiceAlertsEnabledProvider.notifier).toggle(),
                ),
              ),
              _SettingsRow(
                icon: LucideIcons.bellRing,
                iconBg: warn.base,
                title: 'Preizkusi zvok',
                onTap: _runAudioTest,
                trailing: Text(
                  'Predvajaj',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: glass.blue,
                  ),
                ),
              ),
            ],
          ),
          const _GroupFooter(
            'Kratko utiša glasbo brez prekinitve navigacije Google Maps.',
          ),
          const SizedBox(height: 20),

          // Group 3: POMOČ IN NAPRAVA
          const _GroupHeader('POMOČ IN NAPRAVA'),
          _InsetGroup(
            children: <Widget>[
              _SettingsRow(
                icon: LucideIcons.gauge,
                iconBg: const Color(0xFF5856D6),
                title: 'GPS in števec v avtu',
                onTap: () => showSpeedometerCalibrationSheet(context),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '3–7 %',
                      style: AppTypography.tabularBody(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: glass.sub,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: glass.tert,
                    ),
                  ],
                ),
              ),
              _SettingsRow(
                icon: LucideIcons.batteryCharging,
                iconBg: warn.base,
                title: 'Zanesljivost ozadja',
                onTap: () =>
                    ref.read(nativeEngineBridgeProvider).openBatterySettings(),
                trailing: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: glass.tert,
                ),
              ),
              _SettingsRow(
                icon: LucideIcons.shieldCheck,
                iconBg: safe.base,
                title: 'Lokacija in zasebnost',
                onTap: () async {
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
                trailing: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: glass.tert,
                ),
              ),
              _SettingsRow(
                icon: LucideIcons.terminal,
                iconBg: const Color(0xFF636366),
                title: 'Terenski dnevnik',
                onTap: () => FieldDiagnosticsSheet.show(context),
                trailing: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: glass.tert,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'TEMPO 1.0 · 100 % na napravi · Slovenija',
              style: TextStyle(
                fontSize: 11.5,
                color: glass.tert,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
          color: context.glass.sub,
        ),
      ),
    );
  }
}

class _GroupFooter extends StatelessWidget {
  const _GroupFooter(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.35,
          color: context.glass.sub,
        ),
      ),
    );
  }
}

class _InsetGroup extends StatelessWidget {
  const _InsetGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Container(
      decoration: BoxDecoration(
        color: glass.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: glass.border, width: 0.75),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List<Widget>.generate(children.length, (int i) {
          return Column(
            children: <Widget>[
              if (i > 0)
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: 54,
                  color: glass.border,
                ),
              children[i],
            ],
          );
        }),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(7),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 15, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                color: glass.text,
              ),
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );

    if (onTap == null) return content;
    return SpringPress(onTap: onTap, child: content);
  }
}
