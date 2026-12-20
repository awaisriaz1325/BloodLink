import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('defaults: intro not seen, theme follows the phone', () async {
    final settings = await SharedPrefsLocalSettings.create();
    expect(settings.onboardingSeen, isFalse);
    expect(settings.themeMode, ThemeMode.system);
  });

  test('values survive a restart', () async {
    final first = await SharedPrefsLocalSettings.create();
    await first.markOnboardingSeen();
    await first.setThemeMode(ThemeMode.dark);

    final second = await SharedPrefsLocalSettings.create();
    expect(second.onboardingSeen, isTrue);
    expect(second.themeMode, ThemeMode.dark);
  });

  test('an unknown stored theme value falls back to system', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          SharedPrefsLocalSettings.themeModeKey: 'purple',
        });
    final settings = await SharedPrefsLocalSettings.create();
    expect(settings.themeMode, ThemeMode.system);
  });
}
