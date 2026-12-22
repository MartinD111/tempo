import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../strings.dart';

enum LegalDocKind { privacyPolicy, termsOfService }

Future<void> showLegalDocument(BuildContext context, LegalDocKind kind) async {
  final glass = context.glass;
  final t = context.words;
  final isPrivacy = kind == LegalDocKind.privacyPolicy;
  final title = isPrivacy
      ? t('Politika zasebnosti', 'Privacy Policy')
      : t('Pogoji uporabe', 'Terms of Service');
  final sections = isPrivacy
      ? _privacySections(context)
      : _termsSections(context);

  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: glass.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (BuildContext context, ScrollController scroll) => Column(
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(
              color: glass.tert,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: glass.text,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: Icon(Icons.close, color: glass.sub),
                ),
              ],
            ),
          ),
          Divider(height: 0.5, thickness: 0.5, color: glass.border),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                for (final sec in sections) ...<Widget>[
                  Text(
                    sec.heading,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: glass.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sec.body,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.48,
                      color: glass.sub,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  t(
                    'Zadnja posodobitev: 22. december 2026 · AMS d.o.o.',
                    'Last updated: December 22, 2026 · AMS d.o.o.',
                  ),
                  style: TextStyle(fontSize: 12, color: glass.tert),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

List<({String heading, String body})> _privacySections(BuildContext context) {
  final t = context.words;
  return <({String heading, String body})>[
    (
      heading: t('1. Upravljavec podatkov', '1. Data Controller'),
      body: t(
        'Aplikacijo TEMPO zagotavlja AMS d.o.o., [NASLOV], [POŠTNA ŠTEVILKA KRAJ], Slovenija. Kontakt za vprašanja glede zasebnosti: [E-POŠTA].',
        'TEMPO is provided by AMS d.o.o., [ADDRESS], [POSTAL CODE CITY], Slovenia. Privacy contact: [EMAIL].',
      ),
    ),
    (
      heading: t(
        '2. Obdelava podatkov izključno na napravi',
        '2. On-Device Processing Only',
      ),
      body: t(
        'TEMPO uporablja natančno lokacijo (GPS) samo za prikaz trenutne hitrosti, zaznavo vstopa in izstopa iz odseka ter izračun povprečne hitrosti. Vsi izračuni potekajo lokalno na telefonu. Ne zahtevamo uporabniškega računa, ne uporabljamo analitičnih sledilnikov in ne pošiljamo lokacijskih podatkov na strežnik.',
        'TEMPO uses precise location (GPS) strictly to show current speed, detect section entry/exit portals, and compute average speed. All calculations stay on your phone. There is no user account, no analytics tracking, and no location data leaves your device.',
      ),
    ),
    (
      heading: t('3. Lokalna zgodovina voženj', '3. Local Drive History'),
      body: t(
        'Zaključeni odseki se samodejno shranijo izključno v lokalni pomnilnik naprave (ime odseka, povprečna hitrost, omejitev, čas in trajanje — brez surovih GPS sledi). Zgodovino lahko kadar koli izbrišeš posamično ali v celoti v zavihku Zgodovina.',
        'Completed sections are automatically saved strictly in local device storage (section name, average speed, limit, timestamp, and duration — no raw GPS breadcrumb tracks). You can delete individual items or clear all history anytime in the History tab.',
      ),
    ),
    (
      heading: t('4. Obvestila in dovoljenja', '4. Notifications & Permissions'),
      body: t(
        'Dovoljenje za obvestila je neobvezno in služi lokalnim opozorilom ob vstopu, izstopu ali prekoračitvi omejitve. Dovoljenja lahko kadar koli spremeniš v nastavitvah naprave.',
        'Notification permission is optional and used only for local entry, exit, and over-limit alerts. You can revoke any permission anytime in your device settings.',
      ),
    ),
    (
      heading: t('5. Vaše pravice (GDPR / ZVOP-2)', '5. Your Rights (GDPR)'),
      body: t(
        'Ker AMS d.o.o. ne zbira in ne hrani osebnih podatkov na svojih strežnikih, imate popoln nadzor neposredno na svoji napravi (brisanje zgodovine ali odstranitev aplikacije). Za dodatna vprašanja se lahko obrnete na [E-POŠTA].',
        'Because AMS d.o.o. does not collect or store personal data on external servers, you retain full control directly on your device (clearing history or uninstalling the app). For questions contact [EMAIL].',
      ),
    ),
  ];
}

List<({String heading, String body})> _termsSections(BuildContext context) {
  final t = context.words;
  return <({String heading, String body})>[
    (
      heading: t('1. Informativni pripomoček', '1. Informational Aid Only'),
      body: t(
        'TEMPO je informativni vozniški pripomoček in NI uradni merilni instrument. Aplikacija ne nadomešča prometne signalizacije, števca v vozilu ali meritev Policije/DARS.',
        'TEMPO is an informational driving aid and is NOT an official measuring instrument. It does not replace traffic signs, vehicle instruments, or official Police/DARS measurements.',
      ),
    ),
    (
      heading: t('2. Odgovornost voznika', '2. Driver Responsibility'),
      body: t(
        'Voznik je vedno v celoti odgovoren za varno vožnjo in spoštovanje cestnoprometnih predpisov (ZPrCP). Nastavitve in zgodovino uporabljajte samo, ko je vozilo varno parkirano.',
        'The driver remains solely responsible for safe driving and obeying traffic laws (ZPrCP). Interact with settings or history only when safely parked.',
      ),
    ),
    (
      heading: t(
        '3. Omejitve GPS in signalizacije',
        '3. GPS & Signage Limitations',
      ),
      body: t(
        'Predori, vreme, visoke zgradbe in spremenljiva omejitev hitrosti (npr. zaradi del na cesti ali zastojev) lahko vplivajo na natančnost prikaza. Avtomobilski števci serijsko kažejo nekoliko višjo hitrost od GPS hitrosti.',
        'Tunnels, weather, tall structures, and variable speed limits (e.g. roadworks or congestion) may affect readings. Vehicle speedometers typically over-read slightly compared to true GPS speed.',
      ),
    ),
    (
      heading: t('4. Intelektualna lastnina', '4. Intellectual Property'),
      body: t(
        'Aplikacija TEMPO, dizajn in programska koda so last AMS d.o.o. Podatki o odsekih temeljijo na javno znanih koridorjih DARS in OpenStreetMap.',
        'The TEMPO app, design, and software are owned by AMS d.o.o. Section geometry is based on public DARS corridors and OpenStreetMap data.',
      ),
    ),
    (
      heading: t('5. Veljavno pravo', '5. Governing Law'),
      body: t(
        'Za te pogoje velja pravo Republike Slovenije. AMS d.o.o. si pridržuje pravico do posodobitve pogojev z objavo nove različice v aplikaciji in na spletni strani.',
        'These terms are governed by the laws of the Republic of Slovenia. AMS d.o.o. may update these terms by publishing a new version in the app and on the website.',
      ),
    ),
  ];
}
