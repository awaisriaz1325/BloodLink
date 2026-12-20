import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/app/shell/app_drawer.dart';
import 'package:bloodlink/core/config/medical_config.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/matching/domain/eligibility.dart';
import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Donate tab: the donor's own profile and availability.
class DonateScreen extends ConsumerWidget {
  const DonateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(nowProvider);
    final profile = switch (ref.watch(sessionStatusProvider)) {
      SessionReady(:final profile) => profile,
      _ => null,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Donate')),
      drawer: const AppDrawer(),
      body: profile == null || !profile.role.includesDonor
          ? const EmptyState(
              icon: Icons.volunteer_activism,
              title: 'You joined to request blood',
              message: 'Donor features appear here for donors.',
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        if (profile.bloodGroup case final group?)
                          BloodGroupBadge(group: group, size: 64),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.displayName,
                                style: theme.textTheme.titleLarge,
                              ),
                              Text(
                                profile.lastDonationAt == null
                                    ? 'Last donation: not recorded'
                                    : 'Last donation: '
                                          '${formatDate(profile.lastDonationAt!)}',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Card(
                  child: SwitchListTile(
                    title: const Text('Available to donate'),
                    subtitle: Text(
                      profile.available
                          ? 'You can receive requests.'
                          : 'You will not receive requests.',
                    ),
                    value: profile.available,
                    onChanged: (value) => ref
                        .read(profileRepositoryProvider)
                        .setAvailability(profile.uid, available: value),
                  ),
                ),
                Card(
                  child: switch (daysUntilEligible(
                    profile.lastDonationAt,
                    now,
                  )) {
                    0 => const ListTile(
                      leading: Icon(Icons.check_circle_outline),
                      title: Text('You can donate now'),
                    ),
                    final days => ListTile(
                      leading: const Icon(Icons.hourglass_bottom),
                      title: Text(
                        'Eligible again in $days ${days == 1 ? 'day' : 'days'}',
                      ),
                      subtitle: Text(
                        'On ${formatDate(nextEligibleDate(profile.lastDonationAt)!)}',
                      ),
                    ),
                  },
                ),
                const SizedBox(height: 8),
                const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text(MedicalConfig.eligibilityDisclaimer),
                ),
              ],
            ),
    );
  }
}
