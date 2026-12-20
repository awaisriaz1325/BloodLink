import 'package:bloodlink/app/theme/theme_mode_controller.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/presentation/hospital_picker.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/shake/presentation/shake_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final radius = ref.watch(matchRadiusKmProvider);
    final areaId = ref.watch(areaHospitalIdProvider);
    final areaName = areaId == null
        ? null
        : ref.watch(hospitalCatalogProvider).value?.byId(areaId)?.name;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Theme', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto),
                label: Text('System'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode),
                label: Text('Light'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode),
                label: Text('Dark'),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).setMode(s.first),
          ),
          const SizedBox(height: 24),
          Text('Match radius', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: [
              for (final km in MatchRadiusController.options)
                ButtonSegment(value: km, label: Text('$km km')),
            ],
            selected: {radius},
            onSelectionChanged: (s) =>
                ref.read(matchRadiusKmProvider.notifier).set(s.first),
          ),
          const SizedBox(height: 24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.place_outlined),
            title: const Text('My area'),
            subtitle: Text(
              areaName ??
                  (areaId == null
                      ? 'Not set'
                      : 'No longer listed. Pick again.'),
            ),
            trailing: areaId == null
                ? null
                : TextButton(
                    onPressed: () =>
                        ref.read(areaHospitalIdProvider.notifier).set(null),
                    child: const Text('Clear'),
                  ),
            onTap: () async {
              final picked = await showHospitalPicker(context, ref);
              if (picked != null) {
                await ref.read(areaHospitalIdProvider.notifier).set(picked.id);
              }
            },
          ),
          Text(
            'Used when location is off. Stored only on this phone.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.vibration),
            title: const Text('Shake to request'),
            subtitle: const Text(
              'Shake the phone to start an urgent request. You still check '
              'it and tap Post.',
            ),
            value: ref.watch(shakeToRequestProvider),
            onChanged: (on) =>
                ref.read(shakeToRequestProvider.notifier).set(enabled: on),
          ),
        ],
      ),
    );
  }
}
