import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/app/shell/app_drawer.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/impact/domain/impact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Impact tab: the donor's confirmed donations, an "up to" lives figure,
/// and badges. Counts only move when a requester confirms a donation.
class ImpactScreen extends ConsumerWidget {
  const ImpactScreen({super.key});

  static const disclaimer =
      'Lives helped is an estimate: one donation can help up to 3 people. '
      'Final eligibility is decided by the blood bank.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = switch (ref.watch(sessionStatusProvider)) {
      SessionReady(:final profile) => profile,
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Impact')),
      drawer: const AppDrawer(),
      body: profile == null || !profile.role.includesDonor
          ? const EmptyState(
              icon: Icons.emoji_events,
              title: 'Impact is for donors',
              message:
                  'Switch your role to donor or both in your profile to '
                  'start earning badges.',
            )
          : _ImpactBody(impact: Impact.of(profile)),
    );
  }
}

class _ImpactBody extends StatelessWidget {
  const _ImpactBody({required this.impact});

  final Impact impact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = impact.donations;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(
                  Icons.favorite,
                  size: 48,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
                const SizedBox(height: 8),
                Text(
                  '$n ${n == 1 ? 'donation' : 'donations'}',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Up to ${impact.livesUpTo} lives helped',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text('Badges', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.75,
          children: [
            for (final b in impact.earned) _BadgeCard(badge: b, earned: true),
            for (final b in impact.locked) _BadgeCard(badge: b, earned: false),
          ],
        ),
        const SizedBox(height: 24),
        Text('Donation history', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        const _History(),
        const SizedBox(height: 16),
        Text(
          ImpactScreen.disclaimer,
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.badge, required this.earned});

  final ImpactBadge badge;
  final bool earned;

  String get _how => switch (badge) {
    ImpactBadge.criticalResponder => 'Donate for a critical request',
    ImpactBadge(threshold: 1) => 'Your first confirmed donation',
    _ => '${badge.threshold} confirmed donations',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '${badge.title}, ${earned ? 'Earned' : 'Locked'}. $_how',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                earned ? Icons.military_tech : Icons.lock_outline,
                size: 36,
                color: earned ? scheme.primary : scheme.outline,
              ),
              const SizedBox(height: 8),
              Text(
                badge.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                '$_how · ${earned ? 'Earned' : 'Locked'}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Donations counted on this phone, from SQLite.
class _History extends ConsumerWidget {
  const _History();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(donationHistoryProvider).value ?? const [];
    if (entries.isEmpty) {
      return const Text('No donations recorded on this phone yet.');
    }
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Hospital')),
                DataColumn(label: Text('Critical')),
              ],
              rows: [
                for (final e in entries)
                  DataRow(
                    cells: [
                      DataCell(Text(formatDate(e.donatedAt))),
                      DataCell(Text(e.hospital)),
                      DataCell(Text(e.critical ? 'Yes' : '')),
                    ],
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Recorded on this phone',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
