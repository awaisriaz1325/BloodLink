import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/theme/app_theme.dart';
import 'package:bloodlink/app/theme/theme_mode_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Root widget: wires the router and themes from Riverpod providers.
class BloodLinkApp extends ConsumerWidget {
  const BloodLinkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'BloodLink',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
