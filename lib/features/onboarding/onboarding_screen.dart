import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/spring_press.dart';
import '../../core/widgets/tempo_logo.dart';
import '../../tracking/session.dart';
import '../strings.dart';

/// Fast 3-step onboarding tutorial shown on first launch (and replayable from
/// Settings). Step 3 explicitly triggers the native OS permission prompts for
/// precise location and notifications.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.session,
    required this.save,
    required this.onComplete,
  });

  final Session session;
  final SaveSettings save;
  final Future<void> Function() onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;
  bool _requesting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _goToPage(int index) async {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      _controller.jumpToPage(index);
      setState(() => _page = index);
      return;
    }
    await _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: const Cubic(0.32, 0.72, 0.0, 1.0),
    );
  }

  Future<void> _grantAndFinish() async {
    if (_requesting) return;
    setState(() => _requesting = true);
    try {
      await widget.session.requestOnboardingPermissions();
      await widget.save();
    } finally {
      if (mounted) {
        setState(() => _requesting = false);
        await widget.onComplete();
      }
    }
  }

  Future<void> _skipAndFinish() async {
    if (_requesting) return;
    await widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final isSl = Localizations.localeOf(context).languageCode == 'sl';

    return Scaffold(
      backgroundColor: glass.bg,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, -0.58),
                child: Container(
                  width: 380,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        glass.blue.withValues(alpha: glass.isDark ? 0.16 : 0.10),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      SpringPress(
                        onTap: () => widget.save(slovene: !isSl),
                        semanticLabel: t(
                          'Preklopi jezik',
                          'Switch language',
                        ),
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: glass.card,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: glass.border,
                              width: 0.75,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            isSl ? 'SL / EN' : 'EN / SL',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: glass.text,
                            ),
                          ),
                        ),
                      ),
                      SpringPress(
                        onTap: () => widget.save(night: !glass.isDark),
                        semanticLabel: glass.isDark
                            ? t('Preklopi na svetlo temo', 'Light mode')
                            : t('Preklopi na temno temo', 'Dark mode'),
                        child: Container(
                          width: 36,
                          height: 36,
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
                            glass.isDark ? LucideIcons.sun : LucideIcons.moon,
                            size: 16,
                            color: glass.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (int idx) => setState(() => _page = idx),
                    children: <Widget>[
                      _WelcomePage(glass: glass, t: t),
                      _HowItWorksPage(glass: glass, t: t),
                      _PermissionsPage(glass: glass, t: t),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(3, (int i) {
                          final active = i == _page;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: active ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: active ? glass.blue : glass.track,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 18),
                      SpringPress(
                        onTap: _requesting
                            ? null
                            : _page < 2
                            ? () => _goToPage(_page + 1)
                            : _grantAndFinish,
                        semanticLabel: _page < 2
                            ? t('Naprej', 'Continue')
                            : t(
                                'Dovoli dostop in začni',
                                'Allow access & start',
                              ),
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: glass.blue,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _requesting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _page < 2
                                      ? t('Naprej', 'Continue')
                                      : t(
                                          'Dovoli dostop in začni',
                                          'Allow access & start',
                                        ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_page == 2)
                        SpringPress(
                          onTap: _requesting ? null : _skipAndFinish,
                          child: SizedBox(
                            height: 40,
                            child: Center(
                              child: Text(
                                t(
                                  'Preskoči (samo Demo)',
                                  'Skip (Demo only)',
                                ),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: glass.sub,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        SpringPress(
                          onTap: () => _goToPage(2),
                          child: SizedBox(
                            height: 40,
                            child: Center(
                              child: Text(
                                t('Preskoči na dovoljenja', 'Skip to permissions'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: glass.sub,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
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

typedef _Translator = String Function(String sl, String en);

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.glass, required this.t});
  final GlassThemeTokens glass;
  final _Translator t;

  @override
  Widget build(BuildContext context) {
    final safe = glass.semantic(SpeedStatus.safe);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 12),
          const Center(
            child: TempoLogo(size: 96, borderRadius: 24, showGlow: true),
          ),
          const SizedBox(height: 20),
          Text(
            t('Dobrodošli v TEMPO', 'Welcome to TEMPO'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: glass.text,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            t(
              'Sekcijsko merjenje hitrosti na slovenskih avtocestah — 100 % lokalno na tvoji napravi.',
              'Average-speed section monitoring on Slovenian motorways — 100% local on your device.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.42, color: glass.sub),
          ),
          const SizedBox(height: 26),
          Container(
            decoration: BoxDecoration(
              color: glass.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: glass.border, width: 0.75),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                _InfoRow(
                  icon: LucideIcons.route,
                  iconBg: safe.base,
                  title: t('4 uradni odseki DARS', '4 official DARS sections'),
                  description: t(
                    'A1 in A2 z usmerjenimi GPS portali in točnimi omejitvami.',
                    'A1 and A2 with directional GPS portals and speed limits.',
                  ),
                ),
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: 58,
                  color: glass.border,
                ),
                _InfoRow(
                  icon: LucideIcons.gauge,
                  iconBg: glass.blue,
                  title: t(
                    'Trenutna in povprečna hitrost',
                    'Current & average speed',
                  ),
                  description: t(
                    'Dvojni prikaz s samodejnim izračunom pri prekoračitvi.',
                    'Dual readout with dynamic recovery speed when over limit.',
                  ),
                ),
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: 58,
                  color: glass.border,
                ),
                _InfoRow(
                  icon: LucideIcons.lock,
                  iconBg: const Color(0xFF8E8E93),
                  title: t('Lokalna zgodovina', 'Local history'),
                  description: t(
                    'Brez računa, brez oblaka — zgodovina ostane le na telefonu.',
                    'No account, no cloud — history stays on your phone only.',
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

class _HowItWorksPage extends StatelessWidget {
  const _HowItWorksPage({required this.glass, required this.t});
  final GlassThemeTokens glass;
  final _Translator t;

  @override
  Widget build(BuildContext context) {
    final over = glass.semantic(SpeedStatus.over);
    final safe = glass.semantic(SpeedStatus.safe);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 8),
          Text(
            t('Kako deluje', 'How it works'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: glass.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Med vožnjo vidiš obe ključni vrednosti hkrati, ob prekoračitvi pa še priporočeno hitrost.',
              'See both key speeds side by side, plus the recommended slow-down speed if over the limit.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, height: 1.4, color: glass.sub),
          ),
          const SizedBox(height: 24),
          // Mini visual preview: average speed main, current speed smaller below
          Column(
            children: <Widget>[
              Container(
                width: 154,
                height: 154,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: glass.card,
                  border: Border.all(color: over.base, width: 7),
                ),
                alignment: Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          t('POVPREČNA', 'AVERAGE'),
                          style: AppTypography.heroLabel(glass.sub),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '136',
                          style: AppTypography.sheetFinalNumber(over.text),
                        ),
                        Text(
                          'km/h',
                          style: TextStyle(fontSize: 12, color: glass.sub),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      t('TRENUTNA', 'CURRENT'),
                      style: AppTypography.heroLabel(glass.sub),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '128',
                      style: AppTypography.metricValue(glass.text),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'km/h',
                      style: TextStyle(fontSize: 11.5, color: glass.sub),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: over.base,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.arrowDown,
                  size: 18,
                  color: Colors.white,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t(
                      'Za varno povprečje vozi 122 km/h',
                      'Drive 122 km/h to stay within limit',
                    ),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: safe.soft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: safe.line, width: 0.75),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(LucideIcons.info, size: 16, color: safe.text),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t(
                      'Avtomobilski števec serijsko kaže nekoliko več kot dejanski GPS. Vedno upoštevaj prometne znake in razmere na cesti.',
                      'Car speedometers slightly over-read by regulation compared to true GPS speed. Always follow posted road signs.',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: glass.text,
                    ),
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

class _PermissionsPage extends StatelessWidget {
  const _PermissionsPage({required this.glass, required this.t});
  final GlassThemeTokens glass;
  final _Translator t;

  @override
  Widget build(BuildContext context) {
    final safe = glass.semantic(SpeedStatus.safe);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: glass.blue.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.center,
              child: Icon(LucideIcons.shieldCheck, size: 32, color: glass.blue),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            t('Sistemska dovoljenja', 'System permissions'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: glass.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Ob kliku spodaj se odpreta sistemski okni za dovoljenje lokacije in obvestil.',
              'Tapping below opens the native system prompts for location and notifications.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, height: 1.42, color: glass.sub),
          ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              color: glass.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: glass.border, width: 0.75),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                _InfoRow(
                  icon: LucideIcons.navigation,
                  iconBg: glass.blue,
                  title: t(
                    'Natančna lokacija (GPS)',
                    'Precise location (GPS)',
                  ),
                  description: t(
                    'Potrebna za merjenje trenutne in povprečne hitrosti ter zaznavo portalov — tudi ob zaklenjenem zaslonu med aktivno vožnjo.',
                    'Required for live and average speed plus portal detection — including while locked during an active drive.',
                  ),
                ),
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: 58,
                  color: glass.border,
                ),
                _InfoRow(
                  icon: LucideIcons.bell,
                  iconBg: safe.base,
                  title: t('Obvestila (neobvezno)', 'Notifications (optional)'),
                  description: t(
                    'Zvočna in zaslonska opozorila ob vstopu, izstopu ali prekoračitvi omejitve.',
                    'Sound and banner alerts on entry, exit, or when exceeding the limit.',
                  ),
                ),
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: 58,
                  color: glass.border,
                ),
                _InfoRow(
                  icon: LucideIcons.sparkles,
                  iconBg: const Color(0xFF5856D6),
                  title: t(
                    'Samodejni zagon (neobvezno)',
                    'Automatic start (optional)',
                  ),
                  description: t(
                    'Privzeto izklopljen. Če ga vklopiš v Nastavitvah, Tempo najprej razloži in nato prosi za lokacijo v ozadju.',
                    'Off by default. If you turn it on in Settings, Tempo explains first and then asks for background location.',
                  ),
                ),
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: 58,
                  color: glass.border,
                ),
                _InfoRow(
                  icon: LucideIcons.smartphone,
                  iconBg: const Color(0xFF8E8E93),
                  title: t(
                    'Vse ostane na napravi',
                    'Everything stays on device',
                  ),
                  description: t(
                    'Lokacijskih podatkov ne pošiljamo na strežnik. Zgodovina se shranjuje samo lokalno.',
                    'Location data is never sent to a server. History is stored locally only.',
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12.5,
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
