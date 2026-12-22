import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/spring_press.dart';
import '../../tracking/session.dart';
import '../legal/legal_documents.dart';
import '../strings.dart';

Future<void> _discloseAutomatic(BuildContext context, Session s) async {
  if (s.active || s.busy) return;
  final t = context.words;
  final label = s.access.values['backgroundLabel'];
  final accepted = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(t('Samodejni preizkus', 'Automatic experiment')),
      content: Text(
        [
          t(
            'Samodejni preizkus ob zaznanem premiku na kratko preveri GPS, tudi če aplikacija ni odprta. Po prisilnem zaprtju zaznava morda ne bo delovala. Preizkus lahko izklopiš v nastavitvah Tempo. Za ročno vožnjo zadostuje dostop med uporabo.',
            'The automatic experiment briefly checks GPS when movement is detected, even if the app is closed. Detection may fail after force quit. You can turn off the experiment in Tempo settings. Manual drives need only while-in-use access.',
          ),
          if (label != null)
            t(
              'V nastavitvah izberi »$label« in ob vrnitvi ponovno vklopi preizkus. Gibanje je ločena izbira.',
              'Choose “$label” in settings and enable the experiment again on return. Activity recognition is a separate choice.',
            ),
        ].join('\n\n'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(t('Uporabi ročni način', 'Use manual mode')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(t('Nadaljuj', 'Continue')),
        ),
      ],
    ),
  );
  if (accepted != true || !context.mounted || s.active) return;
  await s.automatic(true);
}

class Settings extends StatelessWidget {
  const Settings({
    super.key,
    required this.session,
    required this.save,
    this.onReplayOnboarding,
  });
  final Session session;
  final SaveSettings save;
  final VoidCallback? onReplayOnboarding;

  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final glass = context.glass;
    final safe = glass.semantic(SpeedStatus.safe);
    final warn = glass.semantic(SpeedStatus.warn);
    final s = session;
    final a = s.access;
    final isSl = Localizations.localeOf(context).languageCode == 'sl';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Group 1: VIDEZ IN JEZIK
        _GroupHeader(t('VIDEZ IN JEZIK', 'APPEARANCE & LANGUAGE')),
        _InsetGroup(
          children: [
            _SettingsRow(
              icon: glass.isDark ? LucideIcons.moon : LucideIcons.sun,
              iconBg: const Color(0xFF5856D6),
              title: t('Temni način', 'Dark mode'),
              trailing: CupertinoSwitch(
                value: glass.isDark,
                activeTrackColor: safe.base,
                onChanged: (v) => save(night: v),
              ),
            ),
            _SettingsRow(
              icon: LucideIcons.globe,
              iconBg: glass.blue,
              title: 'Slovenščina',
              subtitle: 'English / Slovenščina',
              trailing: CupertinoSwitch(
                value: isSl,
                activeTrackColor: safe.base,
                onChanged: (v) => save(slovene: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Group 2: OPOZORILA
        _GroupHeader(t('OPOZORILA', 'ALERTS')),
        _InsetGroup(
          children: [
            _SettingsRow(
              icon: LucideIcons.volume2,
              iconBg: safe.base,
              title: t('Opozorila', 'Alerts'),
              trailing: CupertinoSwitch(
                value: s.alerts && a.notifications,
                activeTrackColor: safe.base,
                onChanged: s.busy
                    ? null
                    : (v) async {
                        await s.enableAlerts(v);
                        await save();
                      },
              ),
            ),
            if (a.notifications)
              _SettingsRow(
                icon: LucideIcons.bellRing,
                iconBg: warn.base,
                title: t('Preizkusi obvestilo', 'Test notification'),
                onTap: s.busy ? null : () => s.testAlert(false),
                trailing: Text(
                  t('Pošlji', 'Send'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: glass.blue,
                  ),
                ),
              ),
            if (internal)
              _SettingsRow(
                icon: LucideIcons.mic,
                iconBg: const Color(0xFFFF375F),
                title: t('Preizkusi govor', 'Test speech'),
                onTap: s.busy ? null : () => s.testAlert(true),
                trailing: Text(
                  t('Predvajaj', 'Play'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: glass.blue,
                  ),
                ),
              ),
          ],
        ),
        _GroupFooter(
          t(
            'Za preizkus obvestil se ustavi na varnem.',
            'Park safely before testing notifications.',
          ),
        ),
        const SizedBox(height: 20),

        // Group 3: SAMODEJNI PREIZKUS (debug only)
        if (internal) ...[
          _GroupHeader(t('RAZVOJNO TESTIRANJE', 'DEBUG EXPERIMENT')),
          _InsetGroup(
            children: [
              _SettingsRow(
                icon: LucideIcons.sparkles,
                iconBg: const Color(0xFF8E8E93),
                title: t('Samodejni preizkus', 'Automatic experiment'),
                subtitle: !a.supported
                    ? t(
                        'Na tej napravi ni na voljo.',
                        'Unavailable on this device.',
                      )
                    : a.automatic
                    ? t(
                        'Sprožilec registriran. Zanesljivost še ni preverjena.',
                        'Trigger registered. Reliability is unverified.',
                      )
                    : a.optedIn
                    ? t(
                        'Registracija ni potrjena.',
                        'Registration unconfirmed.',
                      )
                    : t(
                        'Preveri prebujanje GPS brez merjenja odseka.',
                        'Test GPS wake-up without measuring a section.',
                      ),
                trailing: CupertinoSwitch(
                  value: a.optedIn,
                  activeTrackColor: safe.base,
                  onChanged: s.busy || (!a.supported && !a.optedIn)
                      ? null
                      : (v) => v
                            ? _discloseAutomatic(context, s)
                            : s.automatic(false),
                ),
              ),
            ],
          ),
          _GroupFooter(
            t(
              'Brez povezave se sprožilec lahko zakasni. Način osredotočenosti lahko utiša obvestila.',
              'Offline wake-ups may be delayed. Focus can silence alerts.',
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Group 4: NAPRAVA IN POMOČ
        _GroupHeader(t('NAPRAVA IN POMOČ', 'DEVICE & HELP')),
        _InsetGroup(
          children: [
            _SettingsRow(
              icon: LucideIcons.slidersHorizontal,
              iconBg: const Color(0xFF636366),
              title: t('Dovoljenje za lokacijo', 'Location access'),
              subtitle: switch (a.permission) {
                'granted' when a.background => t(
                  'Vedno · natančna',
                  'Always · precise',
                ),
                'granted' => t(
                  'Med uporabo · natančna',
                  'While in use · precise',
                ),
                'approximate' => t(
                  'Približna lokacija',
                  'Approximate location',
                ),
                'serviceDisabled' => t(
                  'Lokacija je izklopljena',
                  'Location services off',
                ),
                'restricted' => t(
                  'Sistemska omejitev',
                  'Restricted by the system',
                ),
                _ => t('Dostop ni odobren', 'Access not granted'),
              },
              onTap: s.busy ? null : s.manageLocation,
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: glass.tert,
              ),
            ),
            if (onReplayOnboarding != null)
              _SettingsRow(
                icon: LucideIcons.compass,
                iconBg: glass.blue,
                title: t('Ponovi uvodni vodič', 'Replay onboarding'),
                onTap: s.busy ? null : onReplayOnboarding,
                trailing: Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: glass.tert,
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),

        // Group 5: PRAVNE INFORMACIJE
        _GroupHeader(t('PRAVNE INFORMACIJE', 'LEGAL')),
        _InsetGroup(
          children: [
            _SettingsRow(
              icon: LucideIcons.shieldCheck,
              iconBg: safe.base,
              title: t('Politika zasebnosti', 'Privacy Policy'),
              onTap: () =>
                  showLegalDocument(context, LegalDocKind.privacyPolicy),
              trailing: Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: glass.tert,
              ),
            ),
            _SettingsRow(
              icon: LucideIcons.fileText,
              iconBg: const Color(0xFF8E8E93),
              title: t('Pogoji uporabe', 'Terms of Service'),
              onTap: () =>
                  showLegalDocument(context, LegalDocKind.termsOfService),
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
            'TEMPO 1.0 · AMS Solutions d.o.o.',
            style: TextStyle(fontSize: 11.5, color: glass.tert),
          ),
        ),
      ],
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
          fontWeight: FontWeight.w600,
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
            children: [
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
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: glass.text,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.3,
                      color: glass.sub,
                    ),
                  ),
                ],
              ],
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

class IssuePanel extends StatelessWidget {
  const IssuePanel({super.key, required this.session});
  final Session session;
  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final reason = switch (session.issue) {
      Issue.approximate => t(
        'V sistemskih nastavitvah za Tempo vklopi natančno lokacijo.',
        'Turn on Precise Location for Tempo in system settings.',
      ),
      Issue.restricted => t(
        'Sistem omejuje dostop do lokacije.',
        'Location access is restricted.',
      ),
      Issue.serviceDisabled => t(
        'Lokacijske storitve so izklopljene.',
        'Location services are off.',
      ),
      Issue.denied => t(
        'Za zagon vožnje dovoli dostop do lokacije med uporabo.',
        'To start a drive, allow location access while using Tempo.',
      ),
      Issue.locationTimeout => t(
        'Sistem se ni odzval na zahtevo za lokacijo. Poskusi znova.',
        'The system did not respond to the location request. Try again.',
      ),
      Issue.background => t(
        'Dostop v ozadju ni potrjen. Ročni način je še na voljo.',
        'Background access unconfirmed. Manual mode remains available.',
      ),
      Issue.stopped => t(
        'Sistem je ustavil vožnjo.',
        'The system stopped this drive.',
      ),
      Issue.alerts => t(
        'Obvestila niso na voljo.',
        'Notifications are unavailable.',
      ),
      Issue.demo => t(
        'Predstavitve ni bilo mogoče naložiti.',
        'Could not load the demo.',
      ),
      _ => t(
        'Stanja ni mogoče potrditi. Poskusi znova.',
        'Could not confirm status. Try again.',
      ),
    };
    return Column(
      children: [
        const SizedBox(height: 12),
        Semantics(liveRegion: true, child: Text(reason)),
        if (!session.active &&
            const [
              Issue.approximate,
              Issue.denied,
              Issue.alerts,
              Issue.background,
              Issue.serviceDisabled,
            ].contains(session.issue))
          TextButton(
            onPressed: session.openSettings,
            child: Text(t('Odpri nastavitve', 'Open settings')),
          ),
      ],
    );
  }
}
