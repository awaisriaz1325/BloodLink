import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Side menu shared by the tab screens. Admin appears only for admins.
class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = switch (ref.watch(sessionStatusProvider)) {
      SessionReady(:final profile) => profile,
      _ => null,
    };

    void open(String route) {
      Navigator.of(context).pop(); // close the drawer
      context.push(route);
    }

    return NavigationDrawer(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Row(
            children: [
              if (profile?.bloodGroup case final group?)
                BloodGroupBadge(group: group)
              else
                CircleAvatar(
                  radius: 24,
                  child: Icon(Icons.person, color: theme.colorScheme.primary),
                ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  profile?.displayName ?? 'BloodLink',
                  style: theme.textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const Divider(indent: 24, endIndent: 24),
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: const Text('Edit profile'),
          onTap: () => open(AppRoutes.editProfile),
        ),
        if (profile?.isAdmin ?? false)
          ListTile(
            leading: const Icon(Icons.admin_panel_settings_outlined),
            title: const Text('Admin'),
            onTap: () => open(AppRoutes.admin),
          ),
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Settings'),
          onTap: () => open(AppRoutes.settings),
        ),
        ListTile(
          leading: const Icon(Icons.local_hospital_outlined),
          title: const Text('Hospitals'),
          onTap: () => open(AppRoutes.hospitals),
        ),
        ListTile(
          leading: const Icon(Icons.help_outline),
          title: const Text('Help'),
          onTap: () => open(AppRoutes.help),
        ),
        const Divider(indent: 24, endIndent: 24),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: () {
            Navigator.of(context).pop();
            ref.read(authRepositoryProvider).signOut();
          },
        ),
      ],
    );
  }
}
