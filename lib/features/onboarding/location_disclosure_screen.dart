import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/spring_press.dart';

/// Native iOS Prominent Disclosure screen shown strictly BEFORE the first OS
/// location permission prompt and before any "Odpri nastavitve" redirect.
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
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 48,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    _DisclosureBody(
                      forSettings: forSettings,
                      showHandle: false,
                      onAcceptLocation: onAcceptLocation,
                      onStartDemoDrive: onStartDemoDrive,
                      onCancel: onCancel,
                    ),
                  ],
                ),
              ),
            );
          },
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
              width: 38,
              height: 4.5,
              decoration: BoxDecoration(
                color: glass.tert,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
        ],
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: glass.border, width: 0.75),
              color: const Color(0xFF0B0D11),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/images/tempo_logo.png',
              fit: BoxFit.cover,
              errorBuilder: (BuildContext _, Object _, StackTrace? _) => Icon(
                LucideIcons.gauge,
                size: 30,
                color: safe.base,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          forSettings
              ? 'Dovoljenje za natančno lokacijo'
              : 'Natančna lokacija za TEMPO',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 1.18,
            color: glass.text,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Za zaznavo vstopa in izstopa na slovenskih odsekih A1 in A2 približna lokacija ne zadošča.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: glass.sub,
          ),
        ),
        const SizedBox(height: 22),
        Container(
          decoration: BoxDecoration(
            color: glass.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: glass.border, width: 0.75),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: <Widget>[
              _DisclosureRow(
                icon: LucideIcons.navigation,
                iconBg: glass.blue,
                title: 'Točen vstopni portal in smer',
                description: 'Loči tvoj vozni pas od nasprotne smeri avtoceste.',
              ),
              Divider(
                height: 0.5,
                thickness: 0.5,
                indent: 58,
                color: glass.border,
              ),
              _DisclosureRow(
                icon: LucideIcons.play,
                iconBg: safe.base,
                title: 'Samo »Med uporabo«',
                description: 'Ročni način ne potrebuje dovoljenja »Vedno«.',
              ),
              Divider(
                height: 0.5,
                thickness: 0.5,
                indent: 58,
                color: glass.border,
              ),
              const _DisclosureRow(
                icon: LucideIcons.lock,
                iconBg: Color(0xFF8E8E93),
                title: '100 % na tvoji napravi',
                description: 'Brez računa, brez oblaka in brez deljenja podatkov.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SpringPress(
          onTap: onAcceptLocation,
          semanticLabel: forSettings
              ? 'Nadaljuj v nastavitve lokacije'
              : 'Nadaljuj in dovoli lokacijo',
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              color: glass.blue,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              forSettings
                  ? 'Nadaljuj v nastavitve lokacije'
                  : 'Nadaljuj in dovoli lokacijo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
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
        if (onCancel != null) ...<Widget>[
          const SizedBox(height: 6),
          SpringPress(
            onTap: onCancel,
            child: SizedBox(
              height: 42,
              child: Center(
                child: Text(
                  'Prekliči',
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
      ],
    );
  }
}

class _DisclosureRow extends StatelessWidget {
  const _DisclosureRow({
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
