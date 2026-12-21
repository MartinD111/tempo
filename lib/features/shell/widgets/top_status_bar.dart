import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/slovenian_formatters.dart';
import '../../../core/widgets/automotive_badges.dart';
import '../../../core/widgets/spring_press.dart';
import '../../../data/models/highway_section.dart';
import '../../../data/models/telemetry_fix.dart';

/// Clean native iOS top navigation bar for the `Vožnja` tab:
/// - Zero dot-pills
/// - Left: `TEMPO` + calm mode subtitle (or active highway shield + route)
///   Long-press opens the Release-safe Field Diagnostics & Demo/GPX sheet.
/// - Right: Circular iOS audio-ducking mute toggle & Light/Dark theme toggle.
class TopStatusBar extends StatelessWidget {
  const TopStatusBar({
    super.key,
    required this.gpsState,
    required this.manualDriveActive,
    required this.isDarkMode,
    required this.voiceAlertsEnabled,
    required this.onToggleVoice,
    required this.onToggleTheme,
    required this.onOpenDiagnostics,
    this.activeSection,
  });

  final GpsSignalState gpsState;
  final bool manualDriveActive;
  final bool isDarkMode;
  final bool voiceAlertsEnabled;
  final VoidCallback onToggleVoice;
  final VoidCallback onToggleTheme;
  final VoidCallback onOpenDiagnostics;
  final HighwaySection? activeSection;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final section = activeSection;

    final String standbySubtitle = switch (gpsState) {
      GpsSignalState.simulated => 'Demo / GPX aktivno',
      GpsSignalState.tunnel => 'Predor · čakam GPS',
      GpsSignalState.searching => 'Iščem GPS signal',
      GpsSignalState.locked =>
        manualDriveActive ? 'Ročni način aktiven' : 'GPS pripravljen',
      GpsSignalState.disabled =>
        manualDriveActive ? 'Ročni način aktiven' : 'Pripravljenost',
    };

    return SizedBox(
      height: 54,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: <Widget>[
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: onOpenDiagnostics,
                child: section != null
                    ? Row(
                        children: <Widget>[
                          HighwayBadge(
                            highway: section.highway,
                            height: 24,
                            fontSize: 11,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  section.routeArrowName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                    color: glass.text,
                                  ),
                                ),
                                Text(
                                  '${SlovenianFormatters.km1(section.lengthKm)} km · ${section.direction}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.tabularBody(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: glass.sub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'TEMPO',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              height: 1.1,
                              color: glass.text,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            standbySubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: glass.sub,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(width: 10),
            SpringPress(
              onTap: onToggleVoice,
              semanticLabel: voiceAlertsEnabled
                  ? 'Utišaj glasovna opozorila'
                  : 'Vklopi glasovna opozorila',
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: glass.card,
                  border: Border.all(color: glass.border, width: 0.75),
                ),
                alignment: Alignment.center,
                child: Icon(
                  voiceAlertsEnabled
                      ? LucideIcons.volume2
                      : LucideIcons.volumeX,
                  size: 17,
                  color: voiceAlertsEnabled ? glass.blue : glass.sub,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SpringPress(
              onTap: onToggleTheme,
              semanticLabel: isDarkMode
                  ? 'Preklopi na svetlo temo'
                  : 'Preklopi na temno temo',
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: glass.card,
                  border: Border.all(color: glass.border, width: 0.75),
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: Icon(
                    isDarkMode ? LucideIcons.sun : LucideIcons.moon,
                    key: ValueKey<bool>(isDarkMode),
                    size: 17,
                    color: glass.text,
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
