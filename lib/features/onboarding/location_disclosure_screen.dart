import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';

/// Google Play & App Store Prominent Disclosure screen shown strictly BEFORE
/// the first OS location permission prompt and before any "Odpri nastavitve"
/// redirect.
///
/// Includes a direct "Preizkusi Demo vožnjo (brez GPS)" escape hatch so store
/// reviewers (including on Wi-Fi iPads without GPS) can test TEMPO immediately.
class LocationDisclosureScreen extends StatelessWidget {
  const LocationDisclosureScreen({
    super.key,
    required this.onAcceptLocation,
    this.onStartDemoDrive,
    this.onCancel,
    this.forSettings = false,
  });

  final VoidCallback onAcceptLocation;
  final VoidCallback? onStartDemoDrive;
  final VoidCallback? onCancel;
  final bool forSettings;

  /// Displays the Prominent Disclosure modal strictly before launching OS Settings
  /// or triggering a location permission prompt from an in-app button.
  static Future<bool> showModal(
    BuildContext context, {
    bool forSettings = false,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        final glass = sheetContext.glass;
        final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + bottomInset),
          child: GlassSurface(
            borderRadius: 28,
            blurSigma: 28,
            color: glass.sheet,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: SingleChildScrollView(
              child: _DisclosureBody(
                forSettings: forSettings,
                showHandle: true,
                onAcceptLocation: () => Navigator.of(sheetContext).pop(true),
                onCancel: () => Navigator.of(sheetContext).pop(false),
              ),
            ),
          ),
        );
      },
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return Material(
      color: glass.bg,
      child: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: _DisclosureBody(
            forSettings: forSettings,
            showHandle: false,
            onAcceptLocation: onAcceptLocation,
            onStartDemoDrive: onStartDemoDrive,
            onCancel: onCancel,
          ),
        ),
      ),
    );
  }
}

class _DisclosureBody extends StatelessWidget {
  const _DisclosureBody({
    required this.forSettings,
    required this.showHandle,
    required this.onAcceptLocation,
    this.onStartDemoDrive,
    this.onCancel,
  });

  final bool forSettings;
  final bool showHandle;
  final VoidCallback onAcceptLocation;
  final VoidCallback? onStartDemoDrive;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final safe = glass.semantic(SpeedStatus.safe);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showHandle) ...<Widget>[
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: glass.track,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: glass.border),
                color: glass.card,
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/images/tempo_logo.png',
                fit: BoxFit.cover,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    Icon(
                  Icons.speed_rounded,
                  size: 28,
                  color: safe.base,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: safe.soft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: safe.line),
                    ),
                    child: Text(
                      'TEMPO · 100 % NA NAPRAVI',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: safe.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    forSettings
                        ? 'Dovoljenje za natančno lokacijo'
                        : 'Zakaj TEMPO potrebuje natančno lokacijo?',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 1.15,
                      color: glass.text,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'TEMPO izračunava povprečno hitrost na slovenskih odsekih sekcijskega merjenja (A1 in A2). Približna lokacija ne zadošča, saj mora aplikacija zaznati točen vstopni portal in smer voznega pasu.',
          style: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: glass.sub,
          ),
        ),
        const SizedBox(height: 16),
        _DisclosurePointCard(
          icon: Icons.my_location_rounded,
          accent: safe.base,
          title: 'Natančen GPS za vstop in smer pasu',
          description:
              'Za zanesljivo ločevanje tvojega voznega pasu od nasprotne smeri ter natančen čas vstopa na merjeni odsek potrebujemo natančno lokacijo (Fine / Precise).',
        ),
        const SizedBox(height: 10),
        const _DisclosurePointCard(
          icon: Icons.play_circle_outline_rounded,
          accent: GlassThemeTokens.warnAmber,
          title: 'Ročni način · samo med uporabo',
          description:
              'TEMPO v Fazi 1 deluje z dovoljenjem »Med uporabo« in sledi le, ko pred vožnjo ročno zaženeš vožnjo. Ne zahteva dovoljenja »Vedno«.',
        ),
        const SizedBox(height: 10),
        _DisclosurePointCard(
          icon: Icons.verified_user_outlined,
          accent: safe.base,
          title: 'Brez strežnikov, brez računa, brez oglasov',
          description:
              'Tvoja lokacija nikoli ne zapusti telefona. Zgodovina odsekov se hrani samo lokalno v napravi in jo lahko kadarkoli izbrišeš.',
        ),
        const SizedBox(height: 20),
        SpringPress(
          onTap: onAcceptLocation,
          semanticLabel: forSettings
              ? 'Razumem, odpri nastavitve lokacije'
              : 'Razumem, dovoli natančno lokacijo',
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: glass.text,
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  forSettings
                      ? Icons.settings_rounded
                      : Icons.gps_fixed_rounded,
                  size: 18,
                  color: glass.bg,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    forSettings
                        ? 'Razumem · Odpri nastavitve lokacije'
                        : 'Razumem · Dovoli natančno lokacijo',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: glass.bg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (onStartDemoDrive != null) ...<Widget>[
          const SizedBox(height: 10),
          SpringPress(
            onTap: onStartDemoDrive,
            semanticLabel: 'Preizkusi Demo vožnjo brez GPS',
            child: GlassSurface(
              height: 48,
              borderRadius: 999,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.route_rounded,
                    size: 17,
                    color: glass.text,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Preizkusi Demo vožnjo (brez GPS)',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: glass.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (onCancel != null) ...<Widget>[
          const SizedBox(height: 10),
          SpringPress(
            onTap: onCancel,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              child: Text(
                'Prekliči',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: glass.sub,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DisclosurePointCard extends StatelessWidget {
  const _DisclosurePointCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    return GlassSurface(
      borderRadius: 18,
      blurSigma: 12,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: glass.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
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
