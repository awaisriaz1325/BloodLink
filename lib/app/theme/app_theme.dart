import 'package:material_ui/material_ui.dart';

/// App-wide Material 3 themes for BloodLink.
///
/// Both themes are generated from one brand seed colour so light and dark
/// stay consistent, and both use the bundled Inter font
/// (see `assets/fonts/` and `pubspec.yaml`).
abstract final class AppTheme {
  /// Brand seed colour: a deep blood red.
  static const Color seed = Color(0xFFC62828);

  /// Family name declared under `flutter: fonts:` in `pubspec.yaml`.
  static const String fontFamily = 'Inter';

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
    );
  }
}
