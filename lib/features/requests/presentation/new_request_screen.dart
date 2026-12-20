import 'dart:async';

import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/hospitals/data/asset_hospital_repository.dart';
import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/hospitals/presentation/hospital_picker.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/presentation/blood_group_chips.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/presentation/outbox_providers.dart';
import 'package:bloodlink/features/requests/presentation/request_providers.dart';
import 'package:bloodlink/features/requests/domain/request_poster.dart';
import 'package:bloodlink/core/network/connectivity_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class NewRequestScreen extends ConsumerStatefulWidget {
  const NewRequestScreen({this.fromShake = false, super.key});

  /// Opened by a shake: start as Critical at "my area", with a banner.
  final bool fromShake;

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

  @override
  void initState() {
    super.initState();
    if (widget.fromShake) {
      _urgency = Urgency.critical;
      unawaited(_prefillArea());
    }
  }

  Future<void> _prefillArea() async {
    final areaId = ref.read(areaHospitalIdProvider);
    if (areaId == null) return;
    final catalog = await ref.read(hospitalCatalogProvider.future);
    final hospital = catalog.byId(areaId);
    if (hospital != null && mounted && _hospital == null) {
      setState(() => _hospital = hospital);
    }
  }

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
    final picked = await showHospitalPicker(context, ref);
    if (picked != null && mounted) setState(() => _hospital = picked);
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
    final messenger = ScaffoldMessenger.of(context);
    final request = NewRequest(
      requesterUid: user.uid,
      bloodGroup: _group!,
      units: _units,
      hospitalId: _hospital!.id,
      hospitalName: _hospital!.name,
      location: _hospital!.coord,
      urgency: _urgency,
      expiresAt: _deadline(now),
    );
    try {
      final waiting = await ref.read(pendingRequestsProvider.future);
      if (waiting.isNotEmpty) {
        setState(
          () => _error =
              'You have a request waiting to send. Delete it or wait '
              'until it sends.',
        );
        return;
      }
      // No network: keep it on the phone; it sends itself later.
      if (!await ref.read(connectivityServiceProvider).isOnline()) {
        await ref.read(pendingRequestsProvider.notifier).add(request);
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              "Saved on this phone. It will be sent when you're back "
              'online.',
            ),
          ),
        );
        if (mounted) context.go(AppRoutes.requests);
        return;
      }
      final outcome = await RequestPoster(ref.read(requestRepositoryProvider))
          .post(request, now: now);
      switch (outcome) {
        case Posted(:final id) || AlreadySent(:final id):
          if (mounted) context.go(AppRoutes.requestDetail(id));
        case AlreadyOpen():
          setState(() => _error = 'You already have an open request.');
      }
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
                if (widget.fromShake)
                  Card(
                    color: theme.colorScheme.tertiaryContainer,
                    child: const ListTile(
                      leading: Icon(Icons.vibration),
                      title: Text(
                        'Started by a shake. Check the details, then post.',
                      ),
                    ),
                  ),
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
