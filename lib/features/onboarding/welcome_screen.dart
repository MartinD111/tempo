import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/spring_press.dart';
import '../../core/widgets/tempo_logo.dart';

/// Polished first-launch welcome screen displayed strictly once before
/// [LocationDisclosureScreen] on a fresh install.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({
    super.key,
    required this.onGetStarted,
    this.onStartDemoDrive,
  });

  final VoidCallback onGetStarted;
  final VoidCallback? onStartDemoDrive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final glass = context.glass;
    final isDark = ref.watch(isDarkModeProvider);
    final safe = glass.semantic(SpeedStatus.safe);

    return Material(
      color: glass.bg,
      child: Stack(
        children: <Widget>[
          // Subtle dual-tone ambient glow echoing the logo's green-to-blue arc
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, -0.52),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 500),
                  opacity: isDark ? 0.16 : 0.11,
                  child: Container(
                    width: 420,
                    height: 360,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          glass.blue,
                          safe.base.withValues(alpha: 0.45),
                          Colors.transparent,
                        ],
                        stops: const <double>[0.0, 0.48, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 36,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        // Top bar with instant theme toggle so the user can preview
                        // the adaptive logo & colors immediately on first launch.
                        Align(
                          alignment: Alignment.centerRight,
                          child: SpringPress(
                            onTap: () =>
                                ref.read(isDarkModeProvider.notifier).toggle(),
                            semanticLabel: isDark
                                ? 'Preklopi na svetlo temo'
                                : 'Preklopi na temno temo',
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: glass.card,
                                border: Border.all(
                                  color: glass.border,
                                  width: 0.75,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                isDark ? LucideIcons.sun : LucideIcons.moon,
                                size: 18,
                                color: glass.text,
                              ),
                            ),
                          ),
                        ),

                        // Hero logo + brand wordmark centered in the free space
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const RiseIn(
                                child: TempoLogo(
                                  size: 132,
                                  borderRadius: 32,
                                  showGlow: true,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                'TEMPO',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  height: 1.05,
                                  color: glass.text,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Sekcijsko merjenje hitrosti\nna slovenskih avtocestah.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  height: 1.42,
                                  fontWeight: FontWeight.w500,
                                  color: glass.sub,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Feature summary card + primary actions
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Container(
                              decoration: BoxDecoration(
                                color: glass.card,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: glass.border,
                                  width: 0.75,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: <Widget>[
                                  _WelcomeFeatureRow(
                                    icon: LucideIcons.route,
                                    iconBg: safe.base,
                                    title: 'Vsi uradni odseki DARS',
                                    description:
                                        'A1 in A2 z natančnimi vstopnimi portali in omejitvami.',
                                  ),
                                  Divider(
                                    height: 0.5,
                                    thickness: 0.5,
                                    indent: 58,
                                    color: glass.border,
                                  ),
                                  _WelcomeFeatureRow(
                                    icon: LucideIcons.gauge,
                                    iconBg: glass.blue,
                                    title: 'Sprotni tempo brez stresa',
                                    description:
                                        'Povprečna hitrost v živo in diskretna zvočna opozorila.',
                                  ),
                                  Divider(
                                    height: 0.5,
                                    thickness: 0.5,
                                    indent: 58,
                                    color: glass.border,
                                  ),
                                  const _WelcomeFeatureRow(
                                    icon: LucideIcons.shieldCheck,
                                    iconBg: Color(0xFF8E8E93),
                                    title: '100 % brez povezave',
                                    description:
                                        'Brez računa, brez oblaka — vse ostane na tvoji napravi.',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            SpringPress(
                              onTap: onGetStarted,
                              semanticLabel: 'Začni z aplikacijo TEMPO',
                              child: Container(
                                height: 52,
                                decoration: BoxDecoration(
                                  color: glass.blue,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: const Text(
                                  'Začni',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            if (onStartDemoDrive != null) ...<Widget>[
                              const SizedBox(height: 8),
                              SpringPress(
                                onTap: onStartDemoDrive,
                                semanticLabel: 'Preizkusi Demo vožnjo brez GPS',
                                child: SizedBox(
                                  height: 44,
                                  child: Center(
                                    child: Text(
                                      'Preizkusi Demo vožnjo brez GPS',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: glass.blue,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeFeatureRow extends StatelessWidget {
  const _WelcomeFeatureRow({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color iconBg;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 16, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.38,
                    color: glass.sub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
