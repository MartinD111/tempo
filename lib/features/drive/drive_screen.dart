import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/tempo_logo.dart';
import '../../domain/section_engine.dart';
import '../../tracking/session.dart';
import '../diagnostics/diagnostics.dart';
import '../settings/settings.dart';
import '../strings.dart';

class DriveScreen extends StatefulWidget {
  const DriveScreen({super.key, required this.session, required this.save});
  final Session session;
  final SaveSettings save;
  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  bool settings = false;
  Session get s => widget.session;
  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final g = context.glass;
    return ListenableBuilder(
      listenable: s,
      builder: (_, child) {
        final showSettings = settings && !s.active;
        return PopScope(
          canPop: !showSettings,
          onPopInvokedWithResult: (pop, result) {
            if (!pop) setState(() => settings = false);
          },
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: g.bg,
              surfaceTintColor: Colors.transparent,
              automaticallyImplyLeading: false,
              centerTitle: false,
              titleSpacing: 22,
              title: GestureDetector(
                onLongPress: internal ? () => diagnostics(context, s) : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const TempoLogo(size: 34),
                    const SizedBox(width: 11),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          showSettings ? t('Nastavitve', 'Settings') : 'TEMPO',
                          style: TextStyle(
                            fontSize: 18,
                            letterSpacing: showSettings ? 0 : 2.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                if (s.demo)
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: Text(
                      'DEMO',
                      style: TextStyle(
                        color: g.semantic(SpeedStatus.warn).text,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                if (!s.active)
                  IconButton(
                    tooltip: showSettings
                        ? t('Zapri', 'Close')
                        : t('Nastavitve', 'Settings'),
                    onPressed: s.busy
                        ? null
                        : () => setState(() => settings = !settings),
                    icon: Icon(
                      showSettings ? Icons.close : Icons.settings_outlined,
                    ),
                  ),
                const SizedBox(width: 12),
              ],
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: SingleChildScrollView(
                    key: ValueKey((showSettings, s.active)),
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (s.issue != null) IssuePanel(session: s),
                        if (showSettings)
                          Settings(session: s, save: widget.save)
                        else if (s.active)
                          _Dashboard(s)
                        else ...[
                          const SizedBox(height: 16),
                          Text(
                            t('Merjenje odseka', 'Section speed'),
                            style: AppTypography.screenTitle(g.text),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            t(
                              'Pred odhodom izberi način vožnje.',
                              'Choose a drive mode before setting off.',
                            ),
                            style: TextStyle(color: g.sub, fontSize: 16),
                          ),
                          const SizedBox(height: 28),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: g.card,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.route_outlined,
                                    size: 36,
                                    color: g.semantic(SpeedStatus.safe).text,
                                  ),
                                  const SizedBox(height: 22),
                                  Text(
                                    t('Preizkus GPS', 'GPS check'),
                                    style: AppTypography.kpiValue(g.text),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    t(
                                      'Preverjenih odsekov še ni. Med vožnjo vidiš le trenutno hitrost GPS. Poti ne shranjujemo.',
                                      'No verified sections yet. A live drive only shows your current GPS speed. Your route is never saved.',
                                    ),
                                    style: TextStyle(
                                      fontSize: 16,
                                      height: 1.4,
                                      color: g.sub,
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  _Action(
                                    label: t('Začni vožnjo', 'Start drive'),
                                    icon: Icons.navigation_outlined,
                                    onTap: s.busy
                                        ? null
                                        : () => disclose(context, s, false),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (s.access.optedIn)
                            Text(
                              t(
                                'Za predstavitev v nastavitvah izklopi samodejni preizkus.',
                                'Turn off the automatic experiment in Settings before trying the demo.',
                              ),
                            )
                          else ...[
                            _Action(
                              label: t('Demo vožnja', 'Demo drive'),
                              icon: Icons.play_circle_outline,
                              onTap: s.busy ? null : s.startDemo,
                              secondary: true,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              t(
                                'Izmišljena pot brez dostopa do GPS.',
                                'Fictional route. No GPS access needed.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: g.sub),
                            ),
                          ],
                        ],
                        if (s.busy)
                          const Padding(
                            padding: EdgeInsets.only(top: 14),
                            child: LinearProgressIndicator(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.icon,
    required this.onTap,
    this.secondary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool secondary;
  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return FilledButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label),
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 56),
        foregroundColor: secondary ? g.text : g.bg,
        backgroundColor: secondary ? g.card : g.text,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard(this.s);
  final Session s;
  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final t = context.words;
    final r = s.reading;
    final status = switch (r.phase) {
      SectionPhase.idle =>
        s.access.validating
            ? t('Preverjanje gibanja', 'Checking movement')
            : r.currentKmh == null
            ? t('Iskanje signala GPS', 'Acquiring GPS')
            : t('Preizkus GPS', 'GPS check'),
      SectionPhase.approaching => t(
        'Približevanje odseku',
        'Approaching section',
      ),
      SectionPhase.measuring => t('Merjenje poteka', 'Measuring'),
      SectionPhase.completed => t('Konec odseka', 'Section complete'),
      SectionPhase.missedEntry => t('Začetka nismo zaznali', 'Entry missed'),
      SectionPhase.degraded => t('Nezanesljiv signal GPS', 'GPS unreliable'),
      SectionPhase.warning => t('Presežena omejitev', 'Over the limit'),
    };
    final limit = r.limitKmh;
    final warn =
        r.phase == SectionPhase.warning ||
        (limit != null &&
            ((r.averageKmh ?? 0) > limit || (r.currentKmh ?? 0) > limit));
    final color = g
        .semantic(
          warn
              ? SpeedStatus.over
              : switch (r.phase) {
                  SectionPhase.missedEntry ||
                  SectionPhase.degraded => SpeedStatus.warn,
                  SectionPhase.idle ||
                  SectionPhase.approaching => SpeedStatus.idle,
                  _ => SpeedStatus.safe,
                },
        )
        .text;
    final avg = r.averageKmh;
    final current = r.currentKmh;
    final meters = r.remainingMeters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.demo)
          Text(
            t(
              'Izmišljena pot  •  pospešen prikaz',
              'Fictional route  •  accelerated replay',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: g.sub),
          ),
        const SizedBox(height: 22),
        Semantics(
          liveRegion: true,
          child: Text(
            status,
            textAlign: TextAlign.center,
            style: AppTypography.kpiValue(color),
          ),
        ),
        const SizedBox(height: 26),
        Text(
          avg != null
              ? t('POVPREČNA HITROST', 'AVERAGE SPEED')
              : t('HITROST GPS', 'GPS SPEED'),
          textAlign: TextAlign.center,
          style: AppTypography.heroLabel(g.sub),
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            (avg ?? current)?.round().toString() ?? '—',
            style: AppTypography.heroNumber(g.text).copyWith(fontSize: 108),
          ),
        ),
        Text(
          'km/h',
          textAlign: TextAlign.center,
          style: AppTypography.kpiValue(g.sub),
        ),
        const SizedBox(height: 28),
        if (r.progress != null)
          LinearProgressIndicator(
            minHeight: 6,
            value: r.progress,
            color: color,
            backgroundColor: g.track,
            borderRadius: BorderRadius.circular(5),
          ),
        const SizedBox(height: 20),
        if (s.demo)
          Wrap(
            alignment: WrapAlignment.spaceAround,
            runSpacing: 16,
            spacing: 12,
            children: [
              if (avg != null && current != null)
                _Metric(t('Trenutna', 'Current'), '${current.round()} km/h'),
              if (meters != null)
                _Metric(
                  r.phase == SectionPhase.approaching
                      ? t('Do začetka', 'To entry')
                      : t('Do konca', 'Remaining'),
                  '${meters.ceil()} m',
                ),
              if (r.limitKmh != null)
                SpeedLimitSign(
                  limitKmh: r.limitKmh!.round(),
                  diameter: 54,
                  fontSize: 19,
                ),
            ],
          )
        else
          Text(
            t(
              'Ni preverjenih odsekov. Povprečje ni na voljo.',
              'No verified sections. Average speed is unavailable.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: g.sub),
          ),
        const SizedBox(height: 25),
        Text(
          warn
              ? t(
                  'Hitrost zmanjšaj postopoma, ko je varno.',
                  'Slow down gradually when safe.',
                )
              : t(
                  'Upoštevaj prometne znake in razmere na cesti.',
                  'Follow road signs and drive to the conditions.',
                ),
          textAlign: TextAlign.center,
          style: TextStyle(color: warn ? color : g.sub, fontSize: 16),
        ),
        const SizedBox(height: 25),
        _Action(
          label: s.demo
              ? t('Končaj predstavitev', 'End demo')
              : s.access.validating
              ? t('Izklopi preizkus', 'Disable experiment')
              : t('Končaj vožnjo', 'Stop drive'),
          icon: Icons.stop_circle_outlined,
          onTap: s.busy ? null : s.stop,
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(label, style: TextStyle(color: context.glass.sub)),
      Text(value, style: AppTypography.kpiValue(context.glass.text)),
    ],
  );
}
