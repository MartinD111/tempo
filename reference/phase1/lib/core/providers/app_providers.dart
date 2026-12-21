import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/models/highway_section.dart';
import '../../data/repositories/history_repository.dart';
import '../../data/repositories/section_repository.dart';
import '../../data/services/car_display_bridge.dart';
import '../../data/services/field_logger.dart';
import '../../data/services/mock_gps_service.dart';
import '../../data/services/native_engine_bridge.dart';
import '../../data/services/preferences_service.dart';

/// Singleton Drift database provider (100% local SQLite).
final appDatabaseProvider = Provider<AppDatabase>((Ref ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final fieldLoggerProvider = Provider<FieldLogger>((Ref ref) {
  final logger = FieldLogger();
  ref.onDispose(logger.dispose);
  return logger;
});

final sectionRepositoryProvider = Provider<SectionRepository>(
  (Ref ref) => SectionRepository(),
);

final historyRepositoryProvider = Provider<HistoryRepository>(
  (Ref ref) => HistoryRepository(ref.watch(appDatabaseProvider)),
);

final preferencesServiceProvider = Provider<PreferencesService>(
  (Ref ref) => PreferencesService(),
);

final nativeEngineBridgeProvider = Provider<NativeEngineBridge>(
  (Ref ref) => NativeEngineBridge(),
);

final mockGpsServiceProvider = Provider<MockGpsService>((Ref ref) {
  final service = MockGpsService();
  ref.onDispose(service.stop);
  return service;
});

final carDisplayBridgeProvider = Provider<CarDisplayBridge>(
  (Ref ref) => CarDisplayBridge(),
);

/// Bundled Slovenian highway average-speed sections (4 official DARS sections).
final highwaySectionsProvider = FutureProvider<List<HighwaySection>>((
  Ref ref,
) async {
  final sections = await ref.watch(sectionRepositoryProvider).loadSections();
  await ref.read(carDisplayBridgeProvider).syncSections(sections);
  return sections;
});

/// Reactive stream of locally stored section completion history.
final historyStreamProvider = StreamProvider<List<SectionRecord>>((Ref ref) {
  return ref.watch(historyRepositoryProvider).watchHistory();
});

/// Dark/Light mode controller (Dark Mode by default, persisted via SharedPreferences).
class ThemeModeNotifier extends Notifier<bool> {
  @override
  bool build() {
    _hydrate();
    return true;
  }

  Future<void> _hydrate() async {
    final saved = await ref.read(preferencesServiceProvider).loadIsDarkMode();
    if (ref.mounted) {
      state = saved;
    }
  }

  Future<void> toggle() async {
    final next = !state;
    state = next;
    await ref.read(preferencesServiceProvider).saveIsDarkMode(next);
  }
}

final isDarkModeProvider = NotifierProvider<ThemeModeNotifier, bool>(
  ThemeModeNotifier.new,
);

/// Tracks whether the user has completed the first-launch Welcome screen.
class OnboardingSeenNotifier extends Notifier<bool> {
  @override
  bool build() {
    _hydrate();
    return true; // Avoids flashing WelcomeScreen for returning users.
  }

  Future<void> _hydrate() async {
    final seen =
        await ref.read(preferencesServiceProvider).loadOnboardingSeen();
    if (ref.mounted) {
      state = seen;
    }
  }

  Future<void> markSeen() async {
    state = true;
    await ref.read(preferencesServiceProvider).saveOnboardingSeen(true);
  }
}

final onboardingSeenProvider = NotifierProvider<OnboardingSeenNotifier, bool>(
  OnboardingSeenNotifier.new,
);

/// Tracks whether the user has seen & accepted TEMPO's Prominent Disclosure
/// before any OS location permission prompt (Google Play requirement).
class DisclosureAcceptedNotifier extends Notifier<bool> {
  @override
  bool build() {
    _hydrate();
    return true; // Hydrated immediately; splash/shell gates permission until confirmed.
  }

  bool _hydrated = false;
  bool get isHydrated => _hydrated;

  Future<void> _hydrate() async {
    final accepted =
        await ref.read(preferencesServiceProvider).loadDisclosureAccepted();
    _hydrated = true;
    if (ref.mounted) {
      state = accepted;
    }
  }

  Future<void> markAccepted() async {
    state = true;
    await ref.read(preferencesServiceProvider).saveDisclosureAccepted(true);
  }

  Future<void> resetForTesting() async {
    state = false;
    await ref.read(preferencesServiceProvider).saveDisclosureAccepted(false);
  }
}

final disclosureAcceptedProvider =
    NotifierProvider<DisclosureAcceptedNotifier, bool>(
  DisclosureAcceptedNotifier.new,
);

/// Audio Ducking voice alerts toggle (enabled by default).
class VoiceAlertsNotifier extends Notifier<bool> {
  @override
  bool build() {
    _hydrate();
    return true;
  }

  Future<void> _hydrate() async {
    final enabled =
        await ref.read(preferencesServiceProvider).loadVoiceAlertsEnabled();
    if (ref.mounted) {
      state = enabled;
    }
  }

  Future<void> toggle() async {
    final next = !state;
    state = next;
    await ref.read(preferencesServiceProvider).saveVoiceAlertsEnabled(next);
  }
}

final voiceAlertsEnabledProvider = NotifierProvider<VoiceAlertsNotifier, bool>(
  VoiceAlertsNotifier.new,
);

/// Active navigation dock tab index (`0`: Vožnja, `1`: Odseki, `2`: Zgodovina, `3`: Nastavitve).
class ActiveTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    if (index >= 0 && index <= 3) {
      state = index;
    }
  }
}

final activeTabProvider = NotifierProvider<ActiveTabNotifier, int>(
  ActiveTabNotifier.new,
);
