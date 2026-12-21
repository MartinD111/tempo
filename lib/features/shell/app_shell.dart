import 'dart:async';

import 'package:flutter/foundation.dart';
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
import '../sections/sections_screen.dart';
import '../settings/settings_sheet.dart';
import 'widgets/ambient_glow.dart';
import 'widgets/floating_glass_dock.dart';
import 'widgets/top_status_bar.dart';

/// Root automotive application shell combining:
/// - First-launch Prominent Disclosure gate (strictly before any OS location prompt)
/// - Background health watchdog on app resume (detects Samsung/Xiaomi kills)
/// - Ambient breathing glow & top GPS / Settings / Light-Dark status bar
/// - 3 tabs (`Vožnja`, `Odseki`, `Zgodovina`) with automatic `WakelockPlus` on `Vožnja`
/// - Floating liquid-glass bottom navigation dock
/// - Spring-animated `Odsek zaključen` completion overlay
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  /// Allows reviewers/users who tap "Preizkusi Demo vožnjo (brez GPS)" to explore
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

  @override
  Widget build(BuildContext context) {
    final glass = context.glass;
    final activeTab = ref.watch(activeTabProvider);
    final isDarkMode = ref.watch(isDarkModeProvider);
    final disclosureAccepted = ref.watch(disclosureAcceptedProvider);
    final driveState = ref.watch(driveControllerProvider);

    ref.listen<int>(activeTabProvider, (int? prev, int next) {
      _syncWakelock(next == 0);
    });

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final showDisclosureGate = !disclosureAccepted && !_demoSessionBypass;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        color: glass.bg,
        child: Stack(
          children: <Widget>[
            // Ambient breathing semantic glow behind the speedometer
            AmbientGlow(
              status: driveState.semanticStatus,
              isStandby: driveState.isStandby,
            ),

            // Main foreground layout
            SafeArea(
              bottom: false,
              child: Column(
                children: <Widget>[
                  TopStatusBar(
                    gpsState: driveState.gpsState,
                    isDarkMode: isDarkMode,
                    isDebugOverride: driveState.isDebugOverride,
                    hasErrorHint: driveState.gpsErrorHint != null,
                    onToggleTheme: () =>
                        ref.read(isDarkModeProvider.notifier).toggle(),
                    onOpenDiagnostics: () =>
                        FieldDiagnosticsSheet.show(context, initialTab: 0),
                    onOpenSettings: () => SettingsSheet.show(context),
                    onOpenDebugDemo: kDebugMode
                        ? () =>
                            FieldDiagnosticsSheet.show(context, initialTab: 1)
                        : null,
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 92 + bottomSafe),
                      child: IndexedStack(
                        index: activeTab,
                        children: const <Widget>[
                          DriveScreen(),
                          SectionsScreen(),
                          HistoryScreen(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Floating liquid-glass bottom dock
            Positioned(
              left: 0,
              right: 0,
              bottom: 20 + bottomSafe,
              child: FloatingGlassDock(
                activeIndex: activeTab,
                onSelect: (int idx) =>
                    ref.read(activeTabProvider.notifier).select(idx),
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

            // Prominent Disclosure gate strictly before first OS location prompt
            if (showDisclosureGate)
              Positioned.fill(
                child: LocationDisclosureScreen(
                  onAcceptLocation: () {
                    unawaited(
                      ref
                          .read(driveControllerProvider.notifier)
                          .acceptDisclosureAndStartDrive(),
                    );
                  },
                  onStartDemoDrive: () {
                    setState(() => _demoSessionBypass = true);
                    ref
                        .read(driveControllerProvider.notifier)
                        .startSectionSimulation(
                          sectionId: 'a1-podmilj-locica-mb',
                          speedKmh: 96.0,
                        );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
