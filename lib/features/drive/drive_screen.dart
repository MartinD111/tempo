import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/spring_press.dart';
import '../../domain/section_engine.dart';
import '../../tracking/session.dart';
import '../diagnostics/diagnostics.dart';
import '../settings/settings.dart';
import '../shell/widgets/ambient_glow.dart';
import '../shell/widgets/floating_glass_dock.dart';
import '../shell/widgets/top_status_bar.dart';
import '../strings.dart';
import 'widgets/speedometer_ring.dart';

class DriveScreen extends StatefulWidget {
  const DriveScreen({super.key, required this.session, required this.save});
  final Session session;
  final SaveSettings save;
  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  int tab = 0;
  Session get s => widget.session;
  void select(int index) => setState(() => tab = index);
  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final t = context.words;
    return ListenableBuilder(
      listenable: s,
      builder: (_, child) {
        final index = s.active ? 0 : tab;
        final r = s.reading;
        final limit = r.limitKmh;
        final over =
            limit != null &&
            ((r.averageKmh ?? 0) > limit || (r.currentKmh ?? 0) > limit);
        final status = over
            ? SpeedStatus.over
            : switch (r.phase) {
                SectionPhase.warning => SpeedStatus.over,
                SectionPhase.degraded ||
                SectionPhase.missedEntry => SpeedStatus.warn,
                SectionPhase.measuring ||
                SectionPhase.completed => SpeedStatus.safe,
                _ => SpeedStatus.idle,
              };
        final title = [
          t('Vožnja', 'Drive'),
          t('Odseki', 'Sections'),
          t('Zgodovina', 'History'),
          t('Nastavitve', 'Settings'),
        ][index];
        return PopScope(
          canPop: index == 0,
          onPopInvokedWithResult: (pop, result) {
            if (!pop) select(0);
          },
          child: Scaffold(
            backgroundColor: g.bg,
            body: Stack(
              children: [
                if (index == 0) AmbientGlow(status: status, isStandby: !s.demo),
                SafeArea(
                  child: Column(
                    children: [
                      if (index == 0)
                        TopStatusBar(
                          standbySubtitle: s.demo
                              ? 'DEMO'
                              : s.access.validating
                              ? t('Preverjanje gibanja', 'Checking movement')
                              : s.running
                              ? t('Ročni način aktiven', 'Manual drive')
                              : t('Pripravljenost', 'Ready'),
                          isDarkMode: g.isDark,
                          voiceAlertsEnabled:
                              s.alerts && s.access.notifications,
                          onToggleVoice: s.busy || s.active
                              ? null
                              : () async {
                                  await s.enableAlerts(
                                    !(s.alerts && s.access.notifications),
                                  );
                                  await widget.save();
                                },
                          onToggleTheme: () => widget.save(night: !g.isDark),
                          onOpenDiagnostics: internal
                              ? () => diagnostics(context, s)
                              : null,
                        ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, c) => SingleChildScrollView(
                            key: ValueKey((index, s.active)),
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: (c.maxHeight - 16).clamp(
                                  0,
                                  double.infinity,
                                ),
                              ),
                              child: index == 0
                                  ? _Drive(s, status)
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const SizedBox(height: 18),
                                        Text(
                                          title,
                                          style: AppTypography.screenTitle(
                                            g.text,
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        if (s.issue != null)
                                          IssuePanel(session: s),
                                        if (index == 1) ...[
                                          Text(
                                            t(
                                              'Preverjenih odsekov še ni.',
                                              'No verified sections yet.',
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          _DemoCard(s, () => select(0)),
                                        ],
                                        if (index == 2)
                                          Container(
                                            padding: const EdgeInsets.all(24),
                                            decoration: BoxDecoration(
                                              color: g.card,
                                              borderRadius:
                                                  BorderRadius.circular(22),
                                            ),
                                            child: Column(
                                              children: [
                                                Icon(
                                                  LucideIcons.clock,
                                                  size: 36,
                                                  color: g.sub,
                                                ),
                                                const SizedBox(height: 14),
                                                Text(
                                                  t(
                                                    'Tempo ne shranjuje zgodovine voženj.',
                                                    'Tempo does not store drive history.',
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                              ],
                                            ),
                                          ),
                                        if (index == 3)
                                          Material(
                                            color: g.card,
                                            borderRadius: BorderRadius.circular(
                                              22,
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: Settings(
                                              session: s,
                                              save: widget.save,
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                      if (!s.active)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 14),
                          child: FloatingGlassDock(
                            activeIndex: index,
                            onSelect: select,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Drive extends StatelessWidget {
  const _Drive(this.s, this.semantic);
  final Session s;
  final SpeedStatus semantic;
  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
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

    final speed = r.averageKmh ?? r.currentKmh;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(height: 6),
        Column(
          children: [
            SpeedometerRing(
              ringFraction: r.progress ?? ((speed ?? 0) / 160),
              displaySpeedKmh: s.active ? speed : 0,
              isActive: r.averageKmh != null,
              status: semantic,
              manualDriveActive: s.active,
            ),
            if (!s.active)
              SpringPress(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(t('Hitrost GPS', 'GPS speed')),
                    content: Text(
                      t(
                        'Števec v vozilu in GPS merita hitrost različno. Slab signal in predori vplivajo na prikaz. Upoštevaj prometne znake in števec vozila.',
                        'GPS and your speedometer measure speed differently. Weak signals and tunnels affect readings. Follow posted signs and your vehicle instruments.',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(t('Zapri', 'Close')),
                      ),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.info, size: 13.5, color: glass.blue),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          t(
                            'Števec ~130 · Zakaj GPS kaže manj?',
                            'Why does GPS show a lower speed?',
                          ),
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
              ),
            if (s.active)
              Text(
                status,
                semanticsLabel: status,
                style: AppTypography.kpiValue(glass.semantic(semantic).text),
              ),
            if (s.issue != null) IssuePanel(session: s),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            children: [
              if (s.active) ...[
                if (s.demo) ...[
                  Text(
                    t(
                      'Izmišljena pot  •  pospešen prikaz',
                      'Fictional route  •  accelerated replay',
                    ),
                    style: TextStyle(color: glass.sub),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _Metric(
                          t('Trenutna GPS', 'Current GPS'),
                          r.currentKmh == null
                              ? '—'
                              : '${r.currentKmh!.round()} km/h',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Metric(
                          r.phase == SectionPhase.approaching
                              ? t('Do začetka', 'To entry')
                              : t('Do konca', 'Remaining'),
                          r.remainingMeters == null
                              ? '—'
                              : '${r.remainingMeters!.ceil()} m',
                        ),
                      ),
                      if (r.limitKmh != null) ...[
                        const SizedBox(width: 10),
                        SpeedLimitSign(limitKmh: r.limitKmh!.round()),
                      ],
                    ],
                  ),
                ] else
                  Text(
                    t(
                      'Ni preverjenih odsekov. Povprečje ni na voljo.',
                      'No verified sections. Average speed is unavailable.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 12),
                Text(
                  semantic == SpeedStatus.over
                      ? t(
                          'Hitrost zmanjšaj postopoma, ko je varno.',
                          'Slow down gradually when safe.',
                        )
                      : t(
                          'Upoštevaj prometne znake in razmere na cesti.',
                          'Follow road signs and drive to the conditions.',
                        ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: glass.sub),
                ),
                const SizedBox(height: 16),
              ],
              _ManualButton(s),
              if (!s.active) ...[
                const SizedBox(height: 10),
                _DemoCard(s, null),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ManualButton extends StatelessWidget {
  const _ManualButton(this.s);
  final Session s;
  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final safe = glass.semantic(SpeedStatus.safe);
    final over = glass.semantic(SpeedStatus.over);
    final isRunning = s.active;
    final label = s.demo
        ? t('Končaj predstavitev', 'End demo')
        : s.access.validating
        ? t('Izklopi preizkus', 'Disable experiment')
        : isRunning
        ? t('Končaj vožnjo', 'Stop drive')
        : t('Začni vožnjo', 'Start drive');
    return RiseIn(
      child: SpringPress(
        onTap: s.busy
            ? null
            : isRunning
            ? s.stop
            : () => disclose(context, s, false),
        semanticLabel: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: isRunning ? glass.card : safe.base,
            borderRadius: BorderRadius.circular(18),
            border: isRunning
                ? Border.all(color: glass.border, width: 0.75)
                : null,
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isRunning
                      ? over.soft
                      : Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Icon(
                  isRunning ? LucideIcons.square : LucideIcons.play,
                  size: 14,
                  color: isRunning ? over.text : Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: isRunning ? glass.text : Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isRunning
                    ? t('Ustavi', 'Stop')
                    : t('Ročni način', 'Manual mode'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isRunning
                      ? over.text
                      : Colors.white.withValues(alpha: 0.90),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard(this.s, this.onStart);
  final Session s;
  final VoidCallback? onStart;
  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final glass = context.glass;
    if (s.access.optedIn) {
      return Text(
        t(
          'Za predstavitev v nastavitvah izklopi samodejni preizkus.',
          'Turn off the automatic experiment in Settings before trying the demo.',
        ),
      );
    }
    final distKmText = t('2,6 km', '2.6 km');
    final etaHint = t('brez GPS', 'without GPS');
    return SpringPress(
      onTap: s.busy
          ? null
          : () {
              onStart?.call();
              s.startDemo();
            },
      child: RiseIn(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: glass.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: glass.border, width: 0.75),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const HighwayBadge(highway: 'DEMO', height: 22, fontSize: 11),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      t('IZMIŠLJEN ODSEK', 'FICTIONAL SECTION'),
                      style: AppTypography.heroLabel(glass.sub),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          t('Demo vožnja', 'Demo drive'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: glass.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          children: <Widget>[
                            Text(
                              distKmText,
                              style: AppTypography.approachValue(glass.text),
                            ),
                            Text(
                              etaHint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.tabularBody(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: glass.sub,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const SpeedLimitSign(
                    limitKmh: 100,
                    diameter: 46,
                    borderWidth: 5,
                    fontSize: 16,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
    decoration: BoxDecoration(
      color: context.glass.card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: context.glass.border, width: 0.75),
    ),
    child: Column(
      children: [
        Text(label, style: TextStyle(color: context.glass.sub)),
        Text(value, style: AppTypography.kpiValue(context.glass.text)),
      ],
    ),
  );
}
