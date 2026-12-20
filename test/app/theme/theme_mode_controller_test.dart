import 'package:bloodlink/app/theme/theme_mode_controller.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

void main() {
  group('themeModeProvider', () {
    test('starts from the saved setting', () {
      final container = ProviderContainer.test(
        overrides: [
          localSettingsProvider.overrideWithValue(
            FakeLocalSettings(themeMode: ThemeMode.light),
          ),
        ],
      );
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    test('setMode changes and saves the theme mode', () async {
      final settings = FakeLocalSettings();
      final container = ProviderContainer.test(
        overrides: [localSettingsProvider.overrideWithValue(settings)],
      );
      expect(container.read(themeModeProvider), ThemeMode.system);

      await container.read(themeModeProvider.notifier).setMode(ThemeMode.dark);

      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(settings.themeMode, ThemeMode.dark);
    });
  });
}
