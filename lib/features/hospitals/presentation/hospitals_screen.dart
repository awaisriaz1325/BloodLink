import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HospitalsScreen extends ConsumerWidget {
  const HospitalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Hospitals')),
      body: switch (ref.watch(hospitalCatalogProvider)) {
        AsyncData(value: final HospitalCatalog catalog) => ListView(
          children: [
            for (final city in {for (final h in catalog.hospitals) h.city}) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  city,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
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
                'Locations ${catalog.attribution}, ODbL. '
                'Live hospital data arrives in a later update.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load hospitals',
          message: 'Please restart the app.',
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
