import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class NewRequestScreen extends ConsumerStatefulWidget {
  const NewRequestScreen({super.key});

  @override
  ConsumerState<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends ConsumerState<NewRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  BloodGroup? _group;
  int _units = 1;
  Hospital? _hospital;
  Urgency _urgency = Urgency.high;

  /// Null means "use the urgency's default deadline".
  DateTime? _customDeadline;
  bool _posting = false;
  String? _error;

  DateTime _deadline(DateTime now) =>
      _customDeadline ?? now.add(_urgency.defaultDeadline);

  String? _deadlineProblem(DateTime now) {
    final d = _deadline(now);
    if (d.isBefore(now.add(NewRequest.minDeadline))) {
      return 'Choose a time at least 1 hour from now';
    }
    if (d.isAfter(now.add(NewRequest.maxDeadline))) {
      return 'Choose a time within 7 days';
    }
    return null;
  }

  Future<void> _pickHospital() async {
    final catalog = await ref.read(hospitalCatalogProvider.future);
    if (!mounted) return;
    final picked = await showModalBottomSheet<Hospital>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _HospitalPicker(catalog: catalog),
    );
    if (picked != null) setState(() => _hospital = picked);
  }

  Future<void> _pickDeadline() async {
    final now = ref.read(clockProvider)();
    final current = _deadline(now);
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: now,
      lastDate: now.add(NewRequest.maxDeadline),
      helpText: 'Needed by (date)',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: 'Needed by (time)',
    );
    if (time == null) return;
    setState(() {
      _customDeadline = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _post() async {
    final user = ref.read(authStateProvider).value;
    final now = ref.read(clockProvider)();
    if (!_formKey.currentState!.validate() ||
        user == null ||
        _group == null ||
        _hospital == null ||
        _deadlineProblem(now) != null) {
      setState(() {});
      return;
    }
    setState(() {
      _posting = true;
      _error = null;
    });
    final repo = ref.read(requestRepositoryProvider);
    try {
      // One open request per person: tidy up a lapsed or broken one first.
      final existingId = await ref.read(
        myOpenRequestIdProvider(user.uid).future,
      );
      if (existingId != null) {
        final existing = await ref.read(requestProvider(existingId).future);
        if (existing == null) {
          await repo.clearStaleLock(user.uid);
        } else if (existing.isLapsedAt(now)) {
          await repo.close(existing, RequestStatus.expired);
        } else {
          setState(() => _error = 'You already have an open request.');
          return;
        }
      }
      final id = await repo.create(
        NewRequest(
          requesterUid: user.uid,
          bloodGroup: _group!,
          units: _units,
          hospitalId: _hospital!.id,
          hospitalName: _hospital!.name,
          location: _hospital!.coord,
          urgency: _urgency,
          expiresAt: _deadline(now),
        ),
      );
      if (mounted) context.go(AppRoutes.requestDetail(id));
    } on Exception {
      if (mounted) {
        setState(
          () => _error =
              'Could not post the request. Check your '
              'connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = ref.watch(nowProvider);
    final uid = ref.watch(authStateProvider).value?.uid;
    final existingId = uid == null
        ? null
        : ref.watch(myOpenRequestIdProvider(uid)).value;
    final existing = existingId == null
        ? null
        : ref.watch(requestProvider(existingId)).value;
    final blocked = existing != null && existing.isLiveAt(now);
    final deadlineProblem = _deadlineProblem(now);

    return Scaffold(
      appBar: AppBar(title: const Text('New request')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (blocked)
                  Card(
                    color: theme.colorScheme.secondaryContainer,
                    child: ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('You already have an open request'),
                      subtitle: const Text('Close it before posting another.'),
                      trailing: TextButton(
                        onPressed: () =>
                            context.go(AppRoutes.requestDetail(existing.id)),
                        child: const Text('View'),
                      ),
                    ),
                  ),
                Text('Blood group needed', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                FormField<BloodGroup>(
                  validator: (_) =>
                      _group == null ? 'Choose a blood group' : null,
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BloodGroupChips(
                        selected: _group,
                        onSelected: (g) {
                          setState(() => _group = g);
                          field.didChange(g);
                        },
                      ),
                      if (field.hasError) _ErrorText(field.errorText!),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text('Units', style: theme.textTheme.titleMedium),
                Row(
                  children: [
                    IconButton.outlined(
                      tooltip: 'Fewer units',
                      onPressed: _units > NewRequest.minUnits
                          ? () => setState(() => _units--)
                          : null,
                      icon: const Icon(Icons.remove),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        '$_units',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'More units',
                      onPressed: _units < NewRequest.maxUnits
                          ? () => setState(() => _units++)
                          : null,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FormField<Hospital>(
                  validator: (_) =>
                      _hospital == null ? 'Choose a hospital' : null,
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.local_hospital),
                        title: Text(_hospital?.name ?? 'Choose hospital'),
                        subtitle: Text(_hospital?.city ?? 'Required'),
                        trailing: const Icon(Icons.arrow_drop_down),
                        onTap: () async {
                          await _pickHospital();
                          field.didChange(_hospital);
                        },
                      ),
                      if (field.hasError) _ErrorText(field.errorText!),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text('Urgency', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                SegmentedButton<Urgency>(
                  segments: [
                    for (final u in Urgency.values)
                      ButtonSegment(value: u, label: Text(u.label)),
                  ],
                  selected: {_urgency},
                  onSelectionChanged: (s) => setState(() => _urgency = s.first),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule),
                  title: Text('Needed by ${formatDateTime(_deadline(now))}'),
                  subtitle: Text(
                    _customDeadline == null
                        ? 'Default for ${_urgency.label.toLowerCase()} '
                              'urgency. Tap to change.'
                        : 'Tap to change.',
                  ),
                  trailing: _customDeadline == null
                      ? null
                      : IconButton(
                          tooltip: 'Use default deadline',
                          icon: const Icon(Icons.restart_alt),
                          onPressed: () =>
                              setState(() => _customDeadline = null),
                        ),
                  onTap: _pickDeadline,
                ),
                if (deadlineProblem != null) _ErrorText(deadlineProblem),
                const SizedBox(height: 8),
                Text(
                  'Your name and phone number are not shown on the request.',
                  style: theme.textTheme.bodySmall,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  _ErrorText(_error!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _posting || blocked ? null : _post,
                  child: _posting
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Post request'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

class _HospitalPicker extends StatefulWidget {
  const _HospitalPicker({required this.catalog});
  final HospitalCatalog catalog;

  @override
  State<_HospitalPicker> createState() => _HospitalPickerState();
}

class _HospitalPickerState extends State<_HospitalPicker> {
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
