import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../diagnostics/field_diagnostics_sheet.dart';
import '../drive/drive_screen.dart';
import '../drive/state/drive_controller.dart';
import '../drive/widgets/completed_section_sheet.dart';
import '../history/history_screen.dart';
import '../onboarding/location_disclosure_screen.dart';
import '../onboarding/welcome_screen.dart';
import '../sections/sections_screen.dart';
import '../settings/settings_sheet.dart';
import 'widgets/ambient_glow.dart';
import 'widgets/floating_glass_dock.dart';
import 'widgets/top_status_bar.dart';

/// Root automotive application shell combining:
/// - First-launch Prominent Disclosure gate (strictly before any OS location prompt)
/// - Background health watchdog on app resume (detects Samsung/Xiaomi kills)
/// - Subtle ambient semantic glow on `Vožnja`
/// - Native iOS 4-tab floating translucent bar (`Vožnja`, `Odseki`, `Zgodovina`, `Nastavitve`)
/// - Automatic `WakelockPlus` on `Vožnja`
/// - Spring-animated `Odsek zaključen` completion overlay
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  /// Allows reviewers/users who tap "Preizkusi Demo vožnjo brez GPS" to explore
  /// the live simulated drive without marking location disclosure accepted.
  bool _demoSessionBypass = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncWakelock(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncWakelock(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isDriveTab = ref.read(activeTabProvider) == 0;
    _syncWakelock(state == AppLifecycleState.resumed && isDriveTab);
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(driveControllerProvider.notifier).checkBackgroundHealthOnResume(),
      );
    }
  }

  void _syncWakelock(bool enable) {
    unawaited(
      WakelockPlus.toggle(enable: enable).catchError((Object _) {
        // Safely ignore platform channel errors in widget tests.
      }),
    );
  }

  void _startDemoBypass() {
    setState(() => _demoSessionBypass = true);
    unawaited(
      ref.read(driveControllerProvider.notifier).startSectionSimulation(
            sectionId: 'a1-podmilj-locica-mb',
            speedKmh: 96.0,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final activeTab = ref.watch(activeTabProvider);
    final isDarkMode = ref.watch(isDarkModeProvider);
    final voiceEnabled = ref.watch(voiceAlertsEnabledProvider);
    final onboardingSeen = ref.watch(onboardingSeenProvider);
    final disclosureAccepted = ref.watch(disclosureAcceptedProvider);
    final driveState = ref.watch(driveControllerProvider);

    ref.listen<int>(activeTabProvider, (int? prev, int next) {
      _syncWakelock(next == 0);
    });

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final showWelcomeGate =
        !onboardingSeen && !disclosureAccepted && !_demoSessionBypass;
    final showDisclosureGate =
        !disclosureAccepted && !_demoSessionBypass && !showWelcomeGate;
    final showOnboardingOverlay = showWelcomeGate || showDisclosureGate;
    final activeSec =
        driveState.isActive ? (driveState.activeSection ?? driveState.completedSummary?.section) : null;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 380),
        color: glass.bg,
        child: Stack(
          children: <Widget>[
            // Ambient semantic glow visible on Drive tab
            if (activeTab == 0)
              AmbientGlow(
                status: driveState.semanticStatus,
                isStandby: driveState.isStandby,
              ),

            // Main foreground layout (hidden from screen readers while onboarding overlay is active)
            ExcludeSemantics(
              excluding: showOnboardingOverlay,
              child: SafeArea(
                bottom: false,
                child: Column(
                children: <Widget>[
                  if (activeTab == 0)
                    TopStatusBar(
                      gpsState: driveState.gpsState,
                      manualDriveActive: driveState.manualDriveActive,
                      isDarkMode: isDarkMode,
                      voiceAlertsEnabled: voiceEnabled,
                      activeSection: activeSec,
                      onToggleVoice: () => ref
                          .read(voiceAlertsEnabledProvider.notifier)
                          .toggle(),
                      onToggleTheme: () =>
                          ref.read(isDarkModeProvider.notifier).toggle(),
                      onOpenDiagnostics: () =>
                          FieldDiagnosticsSheet.show(context, initialTab: 0),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 84 + bottomSafe),
                      child: IndexedStack(
                        index: activeTab,
                        children: const <Widget>[
                          DriveScreen(),
                          SectionsScreen(),
                          HistoryScreen(),
                          SettingsScreen(),
                        ],
                      ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Floating native iOS 4-tab translucent bar
            Positioned(
              left: 0,
              right: 0,
              bottom: 14 + bottomSafe,
              child: ExcludeSemantics(
                excluding: showOnboardingOverlay,
                child: FloatingGlassDock(
                  activeIndex: activeTab,
                  onSelect: (int idx) =>
                      ref.read(activeTabProvider.notifier).select(idx),
                ),
              ),
            ),

            // Animated `Odsek zaključen` overlay sheet
            CompletedSectionSheet(
              visible: driveState.isCompleted,
              summary: driveState.completedSummary,
              onClose: () => ref
                  .read(driveControllerProvider.notifier)
                  .dismissCompletedSheet(),
            ),

            // First-launch onboarding gate: WelcomeScreen -> Prominent Disclosure
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !showWelcomeGate && !showDisclosureGate,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 360),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: showWelcomeGate
                      ? WelcomeScreen(
                          key: const ValueKey<String>('welcome_gate'),
                          onGetStarted: () {
                            unawaited(
                              ref
                                  .read(onboardingSeenProvider.notifier)
                                  .markSeen(),
                            );
                          },
                          onStartDemoDrive: _startDemoBypass,
                        )
                      : showDisclosureGate
                          ? LocationDisclosureScreen(
                              key: const ValueKey<String>('disclosure_gate'),
                              onAcceptLocation: () {
                                unawaited(
                                  ref
                                      .read(driveControllerProvider.notifier)
                                      .acceptDisclosureAndStartDrive(),
                                );
                              },
                              onStartDemoDrive: _startDemoBypass,
                            )
                          : const SizedBox.shrink(
                              key: ValueKey<String>('gate_none'),
                            ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
