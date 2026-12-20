import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/hospitals/data/hospital_providers.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The hospital list: curated places plus OpenStreetMap's, refreshed from
/// the live source when opened if over 30 days old, or on demand.
class HospitalsScreen extends ConsumerStatefulWidget {
  const HospitalsScreen({super.key});

  @override
  ConsumerState<HospitalsScreen> createState() => _HospitalsScreenState();
}

class _HospitalsScreenState extends ConsumerState<HospitalsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(hospitalSyncProvider.notifier).refreshIfStale(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sync = ref.watch(hospitalSyncProvider).value;
    final loading = sync?.loading ?? false;

    ref.listen(hospitalSyncProvider, (before, next) {
      final was = before?.value;
      final now = next.value;
      if (was?.loading == true && now?.failed == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update the list. Showing the saved one.'),
          ),
        );
      }
    });

    final status = switch (sync) {
      HospitalSyncState(loading: true) => 'Updating from OpenStreetMap…',
      HospitalSyncState(:final fetchedAt?) =>
        'Updated from OpenStreetMap on ${formatDate(fetchedAt)}.',
      _ => 'Showing the list built into the app.',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hospitals'),
        actions: [
          IconButton(
            tooltip: 'Update from OpenStreetMap',
            onPressed: loading
                ? null
                : () => ref.read(hospitalSyncProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: switch (ref.watch(hospitalCatalogProvider)) {
        AsyncData(value: final HospitalCatalog catalog) => ListView(
          children: [
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  '${catalog.hospitals.length} hospitals. $status',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
            for (final city in {for (final h in catalog.hospitals) h.city}) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Semantics(
                  header: true,
                  child: Text(
                    city,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
              for (final h in catalog.hospitals.where((h) => h.city == city))
                ListTile(
                  leading: const Icon(Icons.local_hospital_outlined),
                  title: Text(h.name),
                ),
            ],
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Locations ${catalog.attribution}, ODbL. Live data through '
                'the Overpass API. Places added from OpenStreetMap are not '
                'checked by BloodLink.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        AsyncError() => EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load hospitals',
          message: 'Try again in a moment.',
          action: FilledButton(
            onPressed: () => ref.invalidate(hospitalCatalogProvider),
            child: const Text('Try again'),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
