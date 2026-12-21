import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight local preference persistence.
/// Always calls `reload()` before reading to avoid stale values across
/// background/foreground transitions.
class PreferencesService {
  static const String _darkModeKey = 'pref_dark_mode';
  static const String _onboardingSeenKey = 'pref_onboarding_seen_v1';
  static const String _disclosureAcceptedKey = 'pref_disclosure_accepted_v1';
  static const String _voiceAlertsKey = 'pref_voice_alerts_enabled';
  static const String _bgKillDetectedKey = 'pref_bg_kill_detected';

  Future<SharedPreferences> _freshPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs;
  }

  Future<bool> loadIsDarkMode() async {
    final prefs = await _freshPrefs();
    return prefs.getBool(_darkModeKey) ?? true;
  }

  Future<void> saveIsDarkMode(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkModeKey, isDark);
  }

  Future<bool> loadOnboardingSeen() async {
    final prefs = await _freshPrefs();
    return prefs.getBool(_onboardingSeenKey) ?? false;
  }

  Future<void> saveOnboardingSeen(bool seen) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingSeenKey, seen);
  }

  Future<bool> loadDisclosureAccepted() async {
    final prefs = await _freshPrefs();
    return prefs.getBool(_disclosureAcceptedKey) ?? false;
  }

  Future<void> saveDisclosureAccepted(bool accepted) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_disclosureAcceptedKey, accepted);
  }

  Future<bool> loadVoiceAlertsEnabled() async {
    final prefs = await _freshPrefs();
    return prefs.getBool(_voiceAlertsKey) ?? true;
  }

  Future<void> saveVoiceAlertsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_voiceAlertsKey, enabled);
  }

  Future<bool> loadBackgroundKillDetected() async {
    final prefs = await _freshPrefs();
    return prefs.getBool(_bgKillDetectedKey) ?? false;
  }

  Future<void> saveBackgroundKillDetected(bool detected) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bgKillDetectedKey, detected);
  }
}
