import 'package:bloodlink/features/hospitals/presentation/hospital_picker.dart';
import 'package:bloodlink/features/location/domain/location_service.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Explains why BloodLink wants location before Android asks, with a
/// manual "my area" fallback.
Future<void> showLocationSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const LocationSheet(),
    );

class LocationSheet extends ConsumerStatefulWidget {
  const LocationSheet({super.key});

  static const String rationale =
      'BloodLink uses your location only while the app is open, to find '
      'requests near you. It never leaves your phone.';

  @override
  ConsumerState<LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends ConsumerState<LocationSheet> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _allow() => _run(() async {
    final controller = ref.read(locationAccessProvider.notifier);
    await controller.request();
    if (!mounted) return;
    if (ref.read(locationAccessProvider).value == LocationAccess.granted) {
      Navigator.of(context).pop();
    }
  });

  Future<void> _pickArea() async {
    final hospital = await showHospitalPicker(context, ref);
    if (hospital == null || !mounted) return;
    await ref.read(areaHospitalIdProvider.notifier).set(hospital.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = ref.read(locationServiceProvider);
    final access = ref.watch(locationAccessProvider).value;

    final (String label, Future<void> Function()? onPressed) = switch (access) {
      LocationAccess.granted => ('Location is on', null),
      LocationAccess.deniedForever => (
        'Open settings',
        service.openAppSettings,
      ),
      LocationAccess.serviceOff => (
        'Turn on location',
        service.openLocationSettings,
      ),
      LocationAccess.denied || null => ('Allow location', _allow),
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.near_me, size: 40, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              'Find requests near you',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(LocationSheet.rationale, textAlign: TextAlign.center),
            if (access == LocationAccess.deniedForever) ...[
              const SizedBox(height: 8),
              Text(
                'Location was turned off for BloodLink. You can allow it in '
                'Settings, or pick your area instead.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy || onPressed == null
                  ? null
                  : () => _run(onPressed),
              child: Text(label),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : _pickArea,
              child: const Text('Pick my area'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}
