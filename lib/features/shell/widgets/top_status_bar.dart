import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/spring_press.dart';
import '../../strings.dart';

class TopStatusBar extends StatelessWidget {
  const TopStatusBar({
    super.key,
    required this.standbySubtitle,
    required this.isDarkMode,
    required this.voiceAlertsEnabled,
    required this.onToggleVoice,
    required this.onToggleTheme,
    required this.onOpenDiagnostics,
  });

  final String standbySubtitle;
  final bool isDarkMode;
  final bool voiceAlertsEnabled;
  final VoidCallback? onToggleVoice;
  final VoidCallback onToggleTheme;
  final VoidCallback? onOpenDiagnostics;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(42).clamp(54.0, 160.0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: <Widget>[
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: onOpenDiagnostics,
                child: Column(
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
                  ? t('Utišaj zvočna opozorila', 'Mute alerts')
                  : t('Vklopi zvočna opozorila', 'Enable alerts'),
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
                  ? t('Preklopi na svetlo temo', 'Light mode')
                  : t('Preklopi na temno temo', 'Dark mode'),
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
