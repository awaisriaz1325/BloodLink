import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small on-device settings that must survive app restarts.
abstract interface class LocalSettings {
  bool get onboardingSeen;
  Future<void> markOnboardingSeen();

  ThemeMode get themeMode;
  Future<void> setThemeMode(ThemeMode mode);
}

/// [LocalSettings] backed by SharedPreferences.
class SharedPrefsLocalSettings implements LocalSettings {
  SharedPrefsLocalSettings._(this._prefs);

  static const String onboardingSeenKey = 'onboarding_seen';
  static const String themeModeKey = 'theme_mode';

  final SharedPreferencesWithCache _prefs;

  static Future<SharedPrefsLocalSettings> create() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {onboardingSeenKey, themeModeKey},
      ),
    );
    return SharedPrefsLocalSettings._(prefs);
  }

  @override
  bool get onboardingSeen => _prefs.getBool(onboardingSeenKey) ?? false;

  @override
  Future<void> markOnboardingSeen() => _prefs.setBool(onboardingSeenKey, true);

  @override
  ThemeMode get themeMode {
    final stored = _prefs.getString(themeModeKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == stored,
      orElse: () => ThemeMode.system,
    );
  }

  @override
  Future<void> setThemeMode(ThemeMode mode) =>
      _prefs.setString(themeModeKey, mode.name);
}

/// Overridden in `main()` with a ready [SharedPrefsLocalSettings], and in
/// tests with a fake.
final localSettingsProvider = Provider<LocalSettings>(
  (ref) => throw UnimplementedError('localSettingsProvider not overridden'),
);
