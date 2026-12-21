import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../tracking/session.dart';
import '../strings.dart';

Future<void> disclose(BuildContext context, Session s, bool auto) async {
  if (s.active || s.busy) return;
  final t = context.words;
  final label = s.access.values['backgroundLabel'];
  final accepted = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(
        auto
            ? t('Samodejni preizkus', 'Automatic experiment')
            : t('Natančna lokacija', 'Precise location'),
      ),
      content: Text(
        [
          t(
            'Tempo uporablja natančno lokacijo za prikaz hitrosti GPS med vožnjo, tudi ob zaklenjenem zaslonu ali med uporabo druge aplikacije. Izračuni potekajo na telefonu.',
            'Tempo uses precise location to show GPS speed during a drive, including while locked or using another app. Calculations stay on this phone.',
          ),
          if (internal)
            t(
              'Samo ob vklopu samodejnega preizkusa Tempo uporablja natančno lokacijo v ozadju tudi pri zaprti aplikaciji. Ob spremembi položaja ali zaznani vožnji na kratko preveri GPS. Preizkus lahko izklopiš v nastavitvah.',
              'Only if you enable the automatic experiment, Tempo uses precise location in the background even when closed or not in use. A change in position or detected drive triggers a brief GPS check. Turn it off anytime in Settings.',
            ),
          if (auto)
            t(
              'Delovanje po prisilnem zaprtju ni zagotovljeno. Za ročno vožnjo zadostuje dostop med uporabo.',
              'Detection after force quit is not guaranteed. Manual drives need only while-in-use access.',
            ),
          if (auto && label != null)
            t(
              'V nastavitvah izberi »$label« in ob vrnitvi ponovno vklopi preizkus. Gibanje je ločena izbira.',
              'Choose “$label” in settings and enable the experiment again on return. Activity recognition is a separate choice.',
            ),
        ].join('\n\n'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(
            auto
                ? t('Uporabi ročni način', 'Use manual mode')
                : t('Prekliči', 'Cancel'),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(t('Nadaljuj', 'Continue')),
        ),
      ],
    ),
  );
  if (accepted != true || !context.mounted || s.active) return;
  if (auto) {
    await s.automatic(true);
  } else {
    await s.manual();
  }
}

class Settings extends StatelessWidget {
  const Settings({super.key, required this.session, required this.save});
  final Session session;
  final SaveSettings save;
  @override
  Widget build(BuildContext context) {
    final t = context.words;
    final s = session;
    final a = s.access;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          title: Text(t('Temni način', 'Dark mode')),
          value: context.glass.isDark,
          onChanged: (v) => save(night: v),
        ),
        SwitchListTile(
          title: const Text('Slovenščina'),
          subtitle: const Text('English / Slovenščina'),
          value: Localizations.localeOf(context).languageCode == 'sl',
          onChanged: (v) => save(slovene: v),
        ),
        const Divider(),
        SwitchListTile(
          title: Text(t('Opozorila', 'Alerts')),
          value: s.alerts && a.notifications,
          onChanged: s.busy
              ? null
              : (v) async {
                  await s.enableAlerts(v);
                  await save();
                },
          subtitle: Text(
            t(
              'Za preizkus obvestil se ustavi na varnem.',
              'Park safely before testing notifications.',
            ),
          ),
        ),
        if (a.notifications)
          TextButton.icon(
            onPressed: s.busy ? null : () => s.testAlert(false),
            icon: const Icon(Icons.notifications_none),
            label: Text(t('Preizkusi obvestilo', 'Test notification')),
          ),
        if (internal) ...[
          TextButton.icon(
            onPressed: s.busy ? null : () => s.testAlert(true),
            icon: const Icon(Icons.volume_up_outlined),
            label: Text(t('Preizkusi govor', 'Test speech')),
          ),
          const Divider(),
          SwitchListTile(
            title: Text(t('Samodejni preizkus', 'Automatic experiment')),
            value: a.optedIn,
            onChanged: s.busy || (!a.supported && !a.optedIn)
                ? null
                : (v) => v ? disclose(context, s, true) : s.automatic(false),
            subtitle: Text(
              !a.supported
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
                  ? t('Registracija ni potrjena.', 'Registration unconfirmed.')
                  : t(
                      'Preveri prebujanje GPS brez merjenja odseka.',
                      'Test GPS wake-up without measuring a section.',
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              t(
                'Brez povezave se sprožilec lahko zakasni. Način osredotočenosti lahko utiša obvestila.',
                'Offline wake-ups may be delayed. Focus can silence alerts.',
              ),
              style: TextStyle(color: context.glass.sub),
            ),
          ),
        ],
        TextButton.icon(
          onPressed: s.busy ? null : s.openSettings,
          icon: const Icon(Icons.open_in_new),
          label: Text(t('Nastavitve naprave', 'Device settings')),
        ),
      ],
    );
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
        'Za preizkus je potrebna natančna lokacija.',
        'Precise location is required for the GPS check.',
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
        'Dostop do lokacije ni odobren.',
        'Location access was denied.',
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
