import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown while the app works out where to send the user, and when that
/// fails (with a way to retry).
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status = ref.watch(sessionStatusProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bloodtype,
                  size: 88,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text('BloodLink', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 32),
                if (status case SessionError(:final message)) ...[
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      ref
                        ..invalidate(authStateProvider)
                        ..invalidate(profileProvider);
                    },
                    child: const Text('Try again'),
                  ),
                  TextButton(
                    onPressed: () => ref.read(authRepositoryProvider).signOut(),
                    child: const Text('Sign out'),
                  ),
                ] else
                  const CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
