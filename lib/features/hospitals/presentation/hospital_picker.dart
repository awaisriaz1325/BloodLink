import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Searchable hospital list in a bottom sheet. Returns the chosen hospital,
/// or null if dismissed.
Future<Hospital?> showHospitalPicker(
  BuildContext context,
  WidgetRef ref,
) async {
  final catalog = await ref.read(hospitalCatalogProvider.future);
  if (!context.mounted) return null;
  return showModalBottomSheet<Hospital>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => HospitalPickerSheet(catalog: catalog),
  );
}

class HospitalPickerSheet extends StatefulWidget {
  const HospitalPickerSheet({required this.catalog, super.key});
  final HospitalCatalog catalog;

  @override
  State<HospitalPickerSheet> createState() => _HospitalPickerSheetState();
}

class _HospitalPickerSheetState extends State<HospitalPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final matches = widget.catalog.hospitals
        .where(
          (h) =>
              h.name.toLowerCase().contains(q) ||
              h.city.toLowerCase().contains(q),
        )
        .toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search hospitals',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: matches.length,
              itemBuilder: (context, i) => ListTile(
                leading: const Icon(Icons.local_hospital_outlined),
                title: Text(matches[i].name),
                subtitle: Text(matches[i].city),
                onTap: () => Navigator.of(context).pop(matches[i]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Hospital locations ${widget.catalog.attribution}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
