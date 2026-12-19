import 'package:bloodlink/app/theme/theme_mode_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('themeModeProvider', () {
    test('starts by following the phone setting', () {
      final container = ProviderContainer.test();
      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('setMode changes the theme mode', () {
      final container = ProviderContainer.test();
      container.read(themeModeProvider.notifier).setMode(ThemeMode.dark);
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });
  });
}
