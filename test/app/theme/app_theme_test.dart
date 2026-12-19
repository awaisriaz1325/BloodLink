import 'dart:convert';

import 'package:bloodlink/app/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppTheme', () {
    test('light theme is a Material 3 light theme', () {
      final theme = AppTheme.light();
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.brightness, Brightness.light);
    });

    test('dark theme is a Material 3 dark theme', () {
      final theme = AppTheme.dark();
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.brightness, Brightness.dark);
    });

    test('both themes use the bundled Inter font', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        expect(theme.textTheme.bodyMedium!.fontFamily, AppTheme.fontFamily);
        expect(theme.textTheme.titleLarge!.fontFamily, AppTheme.fontFamily);
      }
      expect(AppTheme.fontFamily, 'Inter');
    });

    test('Inter is bundled in the app font manifest', () async {
      final manifest = jsonDecode(
        await rootBundle.loadString('FontManifest.json'),
      ) as List<dynamic>;
      final families = manifest
          .map((dynamic entry) => (entry as Map<String, dynamic>)['family'])
          .toList();
      expect(families, contains(AppTheme.fontFamily));

      final regular = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
      expect(regular.lengthInBytes, greaterThan(0));
    });
  });
}
