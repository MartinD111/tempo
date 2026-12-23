import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'domain/section_engine.dart';
import 'features/drive/drive_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'tracking/car_port.dart';
import 'tracking/session.dart';
import 'tracking/tracking_port.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(TempoApp(port: DevicePort()));
}

class TempoApp extends StatefulWidget {
  const TempoApp({super.key, required this.port, this.locale});
  final TrackingPort port;
  final Locale? locale;
  @override
  State<TempoApp> createState() => _TempoAppState();
}

class _TempoAppState extends State<TempoApp> with WidgetsBindingObserver {
  late final Session session = Session(widget.port, offsetKmh: speedOffsetKmh);
  late final CarPort _car;
  bool dark = true;
  bool _prefsLoaded = false;
  bool _onboardingDone = false;
  late bool sl =
      (widget.locale ?? WidgetsBinding.instance.platformDispatcher.locale)
          .languageCode ==
      'sl';
  SharedPreferences? prefs;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _car = CarPort.session(session);
    unawaited(_init());
  }

  Future<void> _init() async {
    // Preferences and history come first: a wake can start a drive, alert and
    // save a result while the session is still initialising.
    SharedPreferences? p;
    try {
      p = await SharedPreferences.getInstance();
      await p.reload();
      await session.history.load(p);
      session.sl = sl = p.getBool('tempoSl') ?? sl;
      session.alerts = p.getBool('tempoAlerts') ?? false;
    } on Exception {
      p = null;
    }
    await session.init();
    if (!mounted) return;
    setState(() {
      if (p == null) {
        session.issue = Issue.unavailable;
      } else {
        prefs = p;
        dark = p.getBool('pref_dark_mode') ?? true;
        _onboardingDone = p.getBool('pref_onboarding_done') ?? false;
      }
      _prefsLoaded = true;
    });
  }

  Future<void> _completeOnboarding() async {
    if (mounted) setState(() => _onboardingDone = true);
    try {
      final p = prefs ?? await SharedPreferences.getInstance();
      prefs = p;
      await p.setBool('pref_onboarding_done', true);
    } on Exception {
      if (mounted) setState(() => session.issue = Issue.unavailable);
    }
  }

  void _replayOnboarding() {
    setState(() => _onboardingDone = false);
  }

  Future<void> save({bool? night, bool? slovene}) async {
    setState(() {
      dark = night ?? dark;
      session.sl = sl = slovene ?? sl;
    });
    try {
      final p = prefs ?? await SharedPreferences.getInstance();
      final saved = await Future.wait([
        p.setBool('pref_dark_mode', dark),
        p.setBool('tempoSl', sl),
        p.setBool('tempoAlerts', session.alerts),
      ]);
      if (saved.contains(false)) throw const FormatException('settings');
    } on Exception {
      if (mounted) setState(() => session.issue = Issue.unavailable);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    session.visible = state == AppLifecycleState.resumed;
    session.hidden =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    if (state == AppLifecycleState.resumed) unawaited(session.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _car.dispose();
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Tempo',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(isDark: false),
    darkTheme: buildAppTheme(isDark: true),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('sl'), Locale('en')],
    locale: Locale(sl ? 'sl' : 'en'),
    home: !_prefsLoaded
        ? Scaffold(
            backgroundColor: dark
                ? GlassThemeTokens.dark.bg
                : GlassThemeTokens.light.bg,
          )
        : !_onboardingDone
        ? OnboardingScreen(
            session: session,
            save: save,
            onComplete: _completeOnboarding,
          )
        : DriveScreen(
            session: session,
            save: save,
            onReplayOnboarding: _replayOnboarding,
          ),
  );
}
