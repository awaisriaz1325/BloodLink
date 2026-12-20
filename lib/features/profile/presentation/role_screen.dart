import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _roleDetails = {
  UserRole.donor: (Icons.volunteer_activism, 'Get alerts for nearby requests'),
  UserRole.requester: (Icons.local_hospital, 'Post urgent requests'),
  UserRole.both: (Icons.sync_alt, 'Donate and request'),
};

/// Setup step 1: what the user wants to do.
class RoleScreen extends ConsumerWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Step 1 of 2'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'How will you use BloodLink?',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text('You can change this later.'),
            const SizedBox(height: 24),
            for (final role in UserRole.values)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: Icon(
                    _roleDetails[role]!.$1,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(role.title),
                  subtitle: Text(_roleDetails[role]!.$2),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go(AppRoutes.setupProfileFor(role)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
