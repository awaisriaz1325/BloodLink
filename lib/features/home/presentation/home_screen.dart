import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/app/theme/theme_mode_controller.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder home. Replaced by the bottom-tab shell in Phase 2.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final profile = switch (ref.watch(sessionStatusProvider)) {
      SessionReady(:final profile) => profile,
      _ => null,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('BloodLink'),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => ref
                .read(themeModeProvider.notifier)
                .setMode(isDark ? ThemeMode.light : ThemeMode.dark),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bloodtype, size: 72, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                profile == null ? 'Welcome' : 'Hi, ${profile.displayName}',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              if (profile?.bloodGroup case final group?) ...[
                const SizedBox(height: 8),
                Chip(label: Text('Blood group ${group.label}')),
              ],
              const SizedBox(height: 8),
              Text(
                'Requests and the live map arrive in Phase 2.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
