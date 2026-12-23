import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/slovenian_formatters.dart';
import '../../core/widgets/automotive_badges.dart';
import '../../core/widgets/spring_press.dart';
import '../../domain/section_engine.dart';
import '../../tracking/session.dart';
import '../diagnostics/diagnostics.dart';
import '../history/history_screen.dart';
import '../sections/sections_screen.dart';
import '../settings/settings.dart';
import '../shell/widgets/ambient_glow.dart';
import '../shell/widgets/floating_glass_dock.dart';
import '../shell/widgets/top_status_bar.dart';
import '../strings.dart';
import 'widgets/dual_speed_display.dart';

class DriveScreen extends StatefulWidget {
  const DriveScreen({
    super.key,
    required this.session,
    required this.save,
    this.onReplayOnboarding,
  });
  final Session session;
  final SaveSettings save;
  final VoidCallback? onReplayOnboarding;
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
            (roundKmh(r.averageKmh ?? 0) > limit ||
                roundKmh(r.currentKmh ?? 0) > limit);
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
                              : s.automaticDrive
                              ? t('Samodejna vožnja', 'Automatic drive')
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
                      if (s.active || (s.access.validating && index == 0))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                          child: _StopButton(s),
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
                                        if (index == 1)
                                          SectionsScreen(
                                            sections: s.catalog,
                                            demoCard: _DemoCard(
                                              s,
                                              () => select(0),
                                            ),
                                          ),
                                        if (index == 2)
                                          HistoryScreen(store: s.history),
                                        if (index == 3)
                                          Settings(
                                            session: s,
                                            save: widget.save,
                                            onReplayOnboarding:
                                                widget.onReplayOnboarding,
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
  static const _testCurrentPlusThree = bool.fromEnvironment(
    'TEMPO_TEST_SPEED_PLUS_3',
  );
  final Session s;
  final SpeedStatus semantic;
  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final r = s.reading;
    final activeSections = s.catalog.where((s) => s.measurementEnabled).length;
    final status = switch (r.phase) {
      SectionPhase.idle =>
        r.currentKmh == null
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

    final inSection =
        r.phase == SectionPhase.approaching ||
        r.phase == SectionPhase.measuring ||
        r.phase == SectionPhase.warning ||
        r.phase == SectionPhase.completed;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(height: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (s.active)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  status,
                  textAlign: TextAlign.center,
                  semanticsLabel: status,
                  style: AppTypography.kpiValue(glass.semantic(semantic).text),
                ),
              ),
            DualSpeedDisplay(
              currentKmh: s.displayCurrentKmh,
              averageKmh: r.averageKmh,
              status: semantic,
              isActive: s.active,
              showTripAverage: s.running,
              tripAverageKmh: s.tripAverageKmh,
              testCurrentPlusThree: s.running && _testCurrentPlusThree,
              limitKmh: r.limitKmh,
              lengthMeters: r.lengthMeters,
              remainingMeters: r.remainingMeters,
              elapsedSeconds: r.elapsedSeconds,
            ),
            if (!s.active)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Center(
                  child: SpringPress(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(t('Hitrost GPS', 'GPS speed')),
                        content: Text(
                          t(
                            'Števec v vozilu lahko kaže več od dejanske hitrosti. GPS oceni hitrost glede na tla, na prikaz pa vplivajo sprejem signala, predori in glajenje prikaza. Upoštevaj prometne znake in razmere na cesti.',
                            'The vehicle speedometer can read higher than your actual speed. GPS estimates ground speed, and reception, tunnels and display smoothing can affect the reading. Follow posted signs and road conditions.',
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
                                'Zakaj se hitrosti razlikujeta?',
                                'Why do the speed readings differ?',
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
                ),
              ),
            if (s.issue != null) IssuePanel(session: s),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            children: [
              if (s.active) ...[
                if (s.demo)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      t(
                        'Izmišljena pot  •  pospešen prikaz',
                        'Fictional route  •  accelerated replay',
                      ),
                      style: TextStyle(color: glass.sub),
                    ),
                  ),
                if (inSection)
                  _ActiveSectionCard(reading: r, semantic: semantic)
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: glass.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: glass.border, width: 0.75),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.radar, size: 18, color: glass.blue),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            r.phase == SectionPhase.missedEntry
                                ? t(
                                    'Na odseku si: ${r.sectionName}. Začetek je zamujen, meritev se začne ob naslednjem vstopu.',
                                    'You are on ${r.sectionName}. The entry was missed, so measuring starts at the next one.',
                                  )
                                : t(
                                    'Čakanje na vstop v odsek ($activeSections aktivnih odsekov).',
                                    'Waiting for a section entry ($activeSections active sections).',
                                  ),
                            style: TextStyle(fontSize: 13, color: glass.sub),
                          ),
                        ),
                      ],
                    ),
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
              ] else ...[
                if (s.access.permission == 'denied')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      t(
                        'Tempo uporablja natančno lokacijo za merjenje hitrosti med vožnjo, tudi ob zaklenjenem zaslonu. Podatke o lokaciji obdeluje na tej napravi.',
                        'Tempo uses precise location to measure your speed during a drive, including while the screen is locked. It processes location data on this device.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: glass.sub),
                    ),
                  ),
                _StartButton(s),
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

class _StartButton extends StatelessWidget {
  const _StartButton(this.s);
  final Session s;
  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final safe = glass.semantic(SpeedStatus.safe);
    final label = t('Začni vožnjo', 'Start drive');
    return RiseIn(
      child: SpringPress(
        onTap: s.busy ? null : s.manual,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: safe.base,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  LucideIcons.play,
                  size: 14,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                t('Ročni način', 'Manual mode'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.90),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StopButton extends StatelessWidget {
  const _StopButton(this.s);
  final Session s;

  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final label = s.demo
        ? t('Končaj predstavitev', 'End demo')
        : s.access.validating
        ? t('Prekini preverjanje', 'Stop checking')
        : t('Končaj vožnjo', 'Stop drive');

    return SizedBox(
      width: double.infinity,
      child: SpringPress(
        onTap: s.busy ? null : s.stop,
        semanticLabel: label,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: s.busy ? context.glass.sub : const Color(0xFFB91C1C),
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.square, size: 20, color: Colors.white),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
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
          'Za predstavitev v nastavitvah izklopi samodejni zagon.',
          'Turn off automatic start in Settings before trying the demo.',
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

class _ActiveSectionCard extends StatelessWidget {
  const _ActiveSectionCard({required this.reading, required this.semantic});
  final SectionReading reading;
  final SpeedStatus semantic;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final t = context.words;
    final semColor = glass.semantic(semantic).base;
    final rem = reading.remainingMeters;
    final distText = rem == null
        ? '—'
        : rem >= 1000
        ? (Localizations.localeOf(context).languageCode == 'sl'
              ? '${SlovenianFormatters.metersToKm1(rem)} km'
              : '${(rem / 1000.0).toStringAsFixed(1)} km')
        : '${rem.ceil()} m';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: glass.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: glass.border, width: 0.75),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HighwayBadge(
                highway: reading.highway?.isNotEmpty == true
                    ? reading.highway!
                    : 'A1',
                height: 22,
                fontSize: 11,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reading.sectionName?.isNotEmpty == true
                      ? reading.sectionName!
                      : (reading.sectionId ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: glass.text,
                  ),
                ),
              ),
              if (reading.limitKmh != null) ...[
                const SizedBox(width: 8),
                SpeedLimitSign(
                  limitKmh: reading.limitKmh!.round(),
                  diameter: 38,
                  borderWidth: 4.5,
                  fontSize: 13.5,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                reading.phase == SectionPhase.approaching
                    ? t('Do začetka: $distText', 'To entry: $distText')
                    : t('Še $distText', '$distText left'),
                style: AppTypography.tabularBody(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: glass.text,
                ),
              ),
              if (reading.elapsedSeconds != null &&
                  reading.phase != SectionPhase.approaching)
                Text(
                  SlovenianFormatters.durationMinSec(
                    reading.elapsedSeconds!.round(),
                  ),
                  style: AppTypography.tabularBody(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: glass.sub,
                  ),
                ),
            ],
          ),
          if (reading.progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 6,
                color: glass.track,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: reading.progress!.clamp(0.0, 1.0),
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: semColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if ((reading.entryLabel?.isNotEmpty ?? false) ||
              (reading.exitLabel?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    reading.entryLabel ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: glass.sub),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    reading.exitLabel ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 11.5, color: glass.sub),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
