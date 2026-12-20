import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small on-device settings that must survive app restarts.
abstract interface class LocalSettings {
  bool get onboardingSeen;
  Future<void> markOnboardingSeen();

  ThemeMode get themeMode;
  Future<void> setThemeMode(ThemeMode mode);

  /// Hospital picked as "my area" when GPS is off. Stays on the phone.
  String? get areaHospitalId;
  Future<void> setAreaHospitalId(String? id);

  /// How far "For me" looks, in km. Defaults to 10.
  int get matchRadiusKm;
  Future<void> setMatchRadiusKm(int km);

  /// Requests this donor offered to help with, so trips survive restarts.
  Set<String> get offeredRequestIds;
  Future<void> addOfferedRequest(String id);
  Future<void> removeOfferedRequest(String id);

  /// Requests this donor hid with "Not for me". Stays on the phone.
  Set<String> get dismissedRequestIds;
  Future<void> dismissRequest(String id);

  /// Shake gesture opens an urgent request form. Off by default.
  bool get shakeToRequest;
  Future<void> setShakeToRequest(bool enabled);
}

/// [LocalSettings] backed by SharedPreferences.
class SharedPrefsLocalSettings implements LocalSettings {
  SharedPrefsLocalSettings._(this._prefs);

  static const String onboardingSeenKey = 'onboarding_seen';
  static const String themeModeKey = 'theme_mode';
  static const String areaHospitalIdKey = 'area_hospital_id';
  static const String matchRadiusKmKey = 'match_radius_km';
  static const String offeredRequestIdsKey = 'offered_request_ids';
  static const String dismissedRequestIdsKey = 'dismissed_request_ids';
  static const String shakeToRequestKey = 'shake_to_request';

  final SharedPreferencesWithCache _prefs;

  static Future<SharedPrefsLocalSettings> create() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          onboardingSeenKey,
          themeModeKey,
          areaHospitalIdKey,
          matchRadiusKmKey,
          offeredRequestIdsKey,
          dismissedRequestIdsKey,
          shakeToRequestKey,
        },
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

  @override
  String? get areaHospitalId => _prefs.getString(areaHospitalIdKey);

  @override
  Future<void> setAreaHospitalId(String? id) => id == null
      ? _prefs.remove(areaHospitalIdKey)
      : _prefs.setString(areaHospitalIdKey, id);

  @override
  int get matchRadiusKm => _prefs.getInt(matchRadiusKmKey) ?? 10;

  @override
  Future<void> setMatchRadiusKm(int km) => _prefs.setInt(matchRadiusKmKey, km);

  Set<String> _ids(String key) => {...?_prefs.getStringList(key)};

  Future<void> _setIds(String key, Set<String> ids) =>
      _prefs.setStringList(key, ids.toList());

  @override
  Set<String> get offeredRequestIds => _ids(offeredRequestIdsKey);

  @override
  Future<void> addOfferedRequest(String id) =>
      _setIds(offeredRequestIdsKey, offeredRequestIds..add(id));

  @override
  Future<void> removeOfferedRequest(String id) =>
      _setIds(offeredRequestIdsKey, offeredRequestIds..remove(id));

  @override
  Set<String> get dismissedRequestIds => _ids(dismissedRequestIdsKey);

  @override
  Future<void> dismissRequest(String id) =>
      _setIds(dismissedRequestIdsKey, dismissedRequestIds..add(id));

  @override
  bool get shakeToRequest => _prefs.getBool(shakeToRequestKey) ?? false;

  @override
  Future<void> setShakeToRequest(bool enabled) =>
      _prefs.setBool(shakeToRequestKey, enabled);
}

/// Overridden in `main()` with a ready [SharedPrefsLocalSettings], and in
/// tests with a fake.
final localSettingsProvider = Provider<LocalSettings>(
  (ref) => throw UnimplementedError('localSettingsProvider not overridden'),
);
