import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sekcijsko_merjenje/core/providers/app_providers.dart';
import 'package:sekcijsko_merjenje/data/database/app_database.dart';
import 'package:sekcijsko_merjenje/data/models/drive_state.dart';
import 'package:sekcijsko_merjenje/data/models/telemetry_fix.dart';
import 'package:sekcijsko_merjenje/data/services/field_logger.dart';
import 'package:sekcijsko_merjenje/data/services/native_engine_bridge.dart';
import 'package:sekcijsko_merjenje/data/services/preferences_service.dart';
import 'package:sekcijsko_merjenje/features/drive/state/drive_controller.dart';
import 'package:sekcijsko_merjenje/features/onboarding/welcome_screen.dart';
import 'package:sekcijsko_merjenje/main.dart';

class _FakeNativeEngineBridge extends NativeEngineBridge {
  _FakeNativeEngineBridge({
    this.permission = GpsPermissionOutcome.granted,
  });

  GpsPermissionOutcome permission;
  bool serviceRunning = true;
  int requestPermissionCalls = 0;
  int startManualCalls = 0;
  int stopManualCalls = 0;
  final List<String> spokenAlerts = <String>[];

  @override
  Future<GpsPermissionOutcome> checkPermission() async => permission;

  @override
  Future<GpsPermissionOutcome> requestPermission() async {
    requestPermissionCalls++;
    return permission;
  }

  @override
  Future<bool> startManualDrive() async {
    startManualCalls++;
    serviceRunning = true;
    return true;
  }

  @override
  Future<void> stopManualDrive() async {
    stopManualCalls++;
    serviceRunning = false;
  }

  @override
  Future<bool> isManualDriveRunning() async => serviceRunning;

  @override
  Future<bool> speakAlert(
    String text, {
    bool timeSensitive = false,
    String kind = 'enter',
  }) async {
    spokenAlerts.add(text);
    return true;
  }

  @override
  Stream<TelemetryFix> locationStream() => const Stream<TelemetryFix>.empty();
}

class _FakePreferencesService extends PreferencesService {
  _FakePreferencesService({
    this.onboardingSeen = true,
    this.disclosureAccepted = true,
  });

  bool _dark = true;
  bool onboardingSeen;
  bool disclosureAccepted;
  bool _voiceAlertsEnabled = true;
  bool _backgroundKillDetected = false;

  @override
  Future<bool> loadIsDarkMode() async => _dark;

  @override
  Future<void> saveIsDarkMode(bool isDark) async {
    _dark = isDark;
  }

  @override
  Future<bool> loadOnboardingSeen() async => onboardingSeen;

  @override
  Future<void> saveOnboardingSeen(bool seen) async {
    onboardingSeen = seen;
  }

  @override
  Future<bool> loadDisclosureAccepted() async => disclosureAccepted;

  @override
  Future<void> saveDisclosureAccepted(bool accepted) async {
    disclosureAccepted = accepted;
  }

  @override
  Future<bool> loadVoiceAlertsEnabled() async => _voiceAlertsEnabled;

  @override
  Future<void> saveVoiceAlertsEnabled(bool enabled) async {
    _voiceAlertsEnabled = enabled;
  }

  @override
  Future<bool> loadBackgroundKillDetected() async => _backgroundKillDetected;

  @override
  Future<void> saveBackgroundKillDetected(bool detected) async {
    _backgroundKillDetected = detected;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DriveController Phase 1 telemetry & audio engine', () {
    late AppDatabase db;
    late _FakeNativeEngineBridge fakeBridge;
    late FieldLogger fieldLogger;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      fakeBridge = _FakeNativeEngineBridge();
      fieldLogger = FieldLogger(enableFilePersistence: false);
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          nativeEngineBridgeProvider.overrideWithValue(fakeBridge),
          fieldLoggerProvider.overrideWithValue(fieldLogger),
          preferencesServiceProvider.overrideWithValue(_FakePreferencesService()),
        ],
      );
      // Wait for bootstrap to load bundled Slovenian sections JSON.
      container.read(driveControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test(
      'never prompts location on boot, ignores opposite lane, tracks full A1 Podmilj-Ločica section with voice ducking and Drift persistence',
      () async {
        // Prominent Disclosure rule: boot must NEVER call requestPermission().
        expect(fakeBridge.requestPermissionCalls, 0);

        final controller = container.read(driveControllerProvider.notifier);
        final t0 = DateTime(2026, 12, 21, 10, 0, 0);

        // Opposite heading (284.7°, smer Ljubljana) at Podmilj->Ločica entry (expects 104.7°, smer Maribor) must NOT trigger.
        controller.processFix(
          TelemetryFix(
            latitude: 46.183368,
            longitude: 14.838741,
            speedMps: 100 / 3.6,
            headingDeg: 284.7,
            accuracyMeters: 5.0,
            timestamp: t0,
          ),
        );
        expect(container.read(driveControllerProvider).phase, DrivePhase.standby);
        expect(fakeBridge.spokenAlerts, isEmpty);

        // Aligned heading (104.7°, smer Maribor) enters A1 Podmilj -> Ločica!
        controller.processFix(
          TelemetryFix(
            latitude: 46.183368,
            longitude: 14.838741,
            speedMps: 96 / 3.6,
            headingDeg: 104.7,
            accuracyMeters: 5.0,
            timestamp: t0.add(const Duration(seconds: 2)),
          ),
        );
        final activeState = container.read(driveControllerProvider);
        expect(activeState.phase, DrivePhase.active);
        expect(activeState.activeSection?.id, 'a1-podmilj-locica-mb');
        expect(fakeBridge.spokenAlerts.length, 1);
        expect(fakeBridge.spokenAlerts.first, contains('Začetek sekcijskega merjenja'));
        expect(
          fieldLogger.entries.any((FieldLogEntry e) => e.tag == 'ENTER'),
          isTrue,
        );

        // Exit portal after 444 seconds -> 11850 m / 444 s = 96.08 km/h -> 96 km/h
        controller.processFix(
          TelemetryFix(
            latitude: 46.229901,
            longitude: 14.948715,
            speedMps: 96 / 3.6,
            headingDeg: 355.0,
            accuracyMeters: 5.0,
            timestamp: t0.add(const Duration(seconds: 446)),
          ),
        );

        await Future<void>.delayed(const Duration(milliseconds: 50));
        final doneState = container.read(driveControllerProvider);
        expect(doneState.phase, DrivePhase.completed);
        expect(doneState.completedSummary?.roundedAvgKmh, 96);
        expect(doneState.completedSummary?.isWithinLimit, isTrue);
        expect(fakeBridge.spokenAlerts.length, 2);
        expect(fakeBridge.spokenAlerts.last, contains('Končno povprečje 96'));
        expect(
          fieldLogger.entries.any((FieldLogEntry e) => e.tag == 'EXIT'),
          isTrue,
        );

        final savedRecords = await db.getAllRecords();
        expect(savedRecords.length, 1);
        expect(savedRecords.first.highway, 'A1');
        expect(savedRecords.first.sectionName, 'Podmilj – Ločica (Trojane)');
      },
    );

    test('detects OS background service kill on app resume (Samsung/Xiaomi watchdog)',
        () async {
      final controller = container.read(driveControllerProvider.notifier);
      final started = await controller.startManualDrive();
      expect(started, isTrue);
      expect(container.read(driveControllerProvider).manualDriveActive, isTrue);

      // Simulate OS killing the native ForegroundService while app is backgrounded.
      fakeBridge.serviceRunning = false;
      await controller.checkBackgroundHealthOnResume();

      final afterResume = container.read(driveControllerProvider);
      expect(afterResume.manualDriveActive, isFalse);
      expect(afterResume.backgroundKillDetected, isTrue);
      expect(
        fieldLogger.entries.any((FieldLogEntry e) => e.tag == 'BG_WATCHDOG'),
        isTrue,
      );
    });
  });

  group('TEMPO UI & Prominent Disclosure compliance', () {
    testWidgets(
      'shows Prominent Disclosure before any OS permission prompt and supports Demo Drive without GPS',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        final fakeBridge = _FakeNativeEngineBridge(
          permission: GpsPermissionOutcome.denied,
        );
        final fieldLogger = FieldLogger(enableFilePersistence: false);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              nativeEngineBridgeProvider.overrideWithValue(fakeBridge),
              fieldLoggerProvider.overrideWithValue(fieldLogger),
              preferencesServiceProvider.overrideWithValue(
                _FakePreferencesService(
                  onboardingSeen: false,
                  disclosureAccepted: false,
                ),
              ),
            ],
            child: const SekcijskoMerjenjeApp(),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 350));

        // First-launch WelcomeScreen MUST appear first with theme toggle & zero OS permission request.
        expect(find.text('TEMPO'), findsWidgets);
        expect(find.text('Začni'), findsOneWidget);
        expect(fakeBridge.requestPermissionCalls, 0);

        // Toggle theme on WelcomeScreen to verify adaptive logo/theme switching works immediately.
        await tester.tap(
          find.descendant(
            of: find.byType(WelcomeScreen),
            matching: find.bySemanticsLabel('Preklopi na svetlo temo'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          find.descendant(
            of: find.byType(WelcomeScreen),
            matching: find.bySemanticsLabel('Preklopi na temno temo'),
          ),
          findsOneWidget,
        );

        // Advance from WelcomeScreen to Prominent Disclosure.
        await tester.tap(find.text('Začni'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));

        // Prominent Disclosure MUST appear before any OS permission request.
        expect(find.text('Natančna lokacija za TEMPO'), findsOneWidget);
        expect(find.text('Nadaljuj in dovoli lokacijo'), findsOneWidget);
        expect(find.text('Preizkusi Demo vožnjo brez GPS'), findsOneWidget);
        expect(fakeBridge.requestPermissionCalls, 0);

        // Reviewer on iPad without GPS taps Demo Drive -> enters app with zero OS permission prompt.
        final demoButton = find.text('Preizkusi Demo vožnjo brez GPS');
        await tester.ensureVisible(demoButton);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(demoButton);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(fakeBridge.requestPermissionCalls, 0);
        expect(find.text('POVPREČNA HITROST'), findsOneWidget);

        // Cleanly stop simulation & dispose Drift stream timer.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 10));
        await tester.runAsync(db.close);
      },
    );

    testWidgets(
      'renders all 3 Slovenian tabs, Phase 1 manual control, settings & release field diagnostics',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase(NativeDatabase.memory());
        final fakeBridge = _FakeNativeEngineBridge();
        final fieldLogger = FieldLogger(enableFilePersistence: false);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              nativeEngineBridgeProvider.overrideWithValue(fakeBridge),
              fieldLoggerProvider.overrideWithValue(fieldLogger),
              preferencesServiceProvider.overrideWithValue(
                _FakePreferencesService(disclosureAccepted: true),
              ),
            ],
            child: const SekcijskoMerjenjeApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));

        // Verify Drive standby screen in Slovenian with new pure-number iOS UI
        expect(find.text('GPS HITROST'), findsOneWidget);
        expect(find.text('Začni vožnjo'), findsOneWidget);
        expect(find.text('Števec ~130 · Zakaj GPS kaže manj?'), findsOneWidget);
        expect(find.text('Vožnja'), findsOneWidget);
        expect(find.text('Odseki'), findsOneWidget);
        expect(find.text('Zgodovina'), findsOneWidget);
        expect(find.text('Nastavitve'), findsOneWidget);

        // Long-press TEMPO title -> opens release-safe Field Diagnostics console
        await tester.longPress(find.text('TEMPO'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('TERENSKA DIAGNOSTIKA · TEMPO'), findsOneWidget);
        await tester.tap(find.text('Ustavi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Toggle Light/Dark mode on Drive tab
        await tester.tap(find.bySemanticsLabel('Preklopi na svetlo temo'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.bySemanticsLabel('Preklopi na temno temo'), findsOneWidget);

        // Switch to Odseki tab
        await tester.tap(find.text('Odseki'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          find.text('Uradna sekcijska merjenja DARS v Sloveniji'),
          findsOneWidget,
        );
        expect(find.text('A1'), findsWidgets);

        // Switch to Zgodovina tab
        await tester.tap(find.text('Zgodovina'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Shranjeno samo v tej napravi'), findsOneWidget);
        expect(find.text('Zgodovina je prazna'), findsOneWidget);

        // Switch to Nastavitve tab (4th tab, simplified iOS InsetGrouped)
        await tester.tap(find.text('Nastavitve'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('SLEDENJE'), findsOneWidget);
        expect(find.text('ZVOK'), findsOneWidget);
        expect(find.text('Preizkusi zvok'), findsOneWidget);

        // Cleanly dispose widget tree & Drift zero-duration stream timer.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 10));
        await tester.runAsync(db.close);
      },
    );
  });
}
