import 'package:bloodlink/core/format/date_format.dart';
import 'package:bloodlink/core/widgets/empty_state.dart';
import 'package:bloodlink/features/admin/data/firestore_admin_repository.dart';
import 'package:bloodlink/features/admin/domain/report.dart';
import 'package:bloodlink/features/admin/presentation/admin_providers.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Admin-only moderation: a sortable, filterable table of recent requests,
/// and the queue of user reports. The route is guarded; the rules enforce
/// it again on every write.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportCount = ref.watch(openReportsProvider).value?.length;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Moderation'),
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Requests'),
              Tab(
                text: reportCount == null
                    ? 'Reports'
                    : 'Reports ($reportCount)',
              ),
            ],
          ),
        ),
        body: const TabBarView(children: [_RequestsTab(), _ReportsTab()]),
      ),
    );
  }
}

Future<void> _run(
  BuildContext context,
  Future<void> Function() action,
  String done,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } on Object {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'That did not go through. Check your connection, and that the '
          'latest rules are published.',
        ),
      ),
    );
  }
}

class _RequestsTab extends ConsumerStatefulWidget {
  const _RequestsTab();

  @override
  ConsumerState<_RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends ConsumerState<_RequestsTab> {
  AdminFilter _filter = AdminFilter.open;
  AdminSort _sort = AdminSort.urgency;
  bool _ascending = true;

  static const _columns = [
    ('Group', AdminSort.group),
    ('Hospital', AdminSort.hospital),
    ('Urgency', AdminSort.urgency),
    ('Status', AdminSort.status),
    ('Expires', AdminSort.expires),
  ];

  void _sortBy(AdminSort by) => setState(() {
    _ascending = _sort == by ? !_ascending : true;
    _sort = by;
  });

  Future<void> _actions(BloodRequest r) async {
    final repo = ref.read(adminRepositoryProvider);
    final open = r.status == RequestStatus.open;
    final choice = await showModalBottomSheet<_Action>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                '${r.bloodGroup.label} · ${r.units} at ${r.hospitalName}',
              ),
              subtitle: Text('${r.status.label} · ${r.urgency.label}'),
            ),
            const Divider(),
            ListTile(
              leading: Icon(r.verified ? Icons.remove_done : Icons.verified),
              title: Text(
                r.verified ? 'Remove verified badge' : 'Mark verified',
              ),
              onTap: () => Navigator.pop(context, _Action.verify),
            ),
            ListTile(
              leading: Icon(r.flagged ? Icons.visibility : Icons.flag),
              title: Text(
                r.flagged ? 'Unflag and show again' : 'Flag and hide',
              ),
              onTap: () => Navigator.pop(context, _Action.flag),
            ),
            if (open) ...[
              ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: const Text('Mark fulfilled'),
                onTap: () => Navigator.pop(context, _Action.fulfil),
              ),
              ListTile(
                leading: const Icon(Icons.cancel_outlined),
                title: const Text('Cancel request'),
                onTap: () => Navigator.pop(context, _Action.cancel),
              ),
            ],
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final (Future<void> Function() action, String done) = switch (choice) {
      _Action.verify => (
        () => repo.moderate(r.id, verified: !r.verified),
        r.verified ? 'Verified badge removed.' : 'Marked verified.',
      ),
      _Action.flag => (
        () => repo.moderate(r.id, flagged: !r.flagged),
        r.flagged
            ? 'Shown to donors again.'
            : 'Flagged and hidden from donors.',
      ),
      _Action.fulfil => (
        () => repo.moderate(r.id, status: RequestStatus.fulfilled),
        'Marked fulfilled.',
      ),
      _Action.cancel => (
        () => repo.moderate(r.id, status: RequestStatus.cancelled),
        'Request cancelled.',
      ),
    };
    if (mounted) await _run(context, action, done);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filters = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Wrap(
        spacing: 8,
        children: [
          for (final f in AdminFilter.values)
            ChoiceChip(
              label: Text(f.label),
              selected: _filter == f,
              onSelected: (_) => setState(() => _filter = f),
            ),
        ],
      ),
    );

    return switch (ref.watch(adminRequestsProvider)) {
      AsyncData(:final value) => () {
        final rows = sortRequests(
          value.where(_filter.keeps),
          _sort,
          ascending: _ascending,
        );
        return ListView(
          children: [
            filters,
            if (rows.isEmpty)
              const SizedBox(
                height: 320,
                child: EmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'Nothing here',
                  message: 'No requests match this filter.',
                ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  showCheckboxColumn: false,
                  sortColumnIndex: _columns.indexWhere((c) => c.$2 == _sort),
                  sortAscending: _ascending,
                  columns: [
                    for (final (label, by) in _columns)
                      DataColumn(
                        label: Text(label),
                        onSort: (_, _) => _sortBy(by),
                      ),
                    const DataColumn(label: Text('Checks')),
                  ],
                  rows: [
                    for (final r in rows)
                      DataRow(
                        key: ValueKey('admin-row-${r.id}'),
                        onSelectChanged: (_) => _actions(r),
                        cells: [
                          DataCell(Text('${r.bloodGroup.label} ×${r.units}')),
                          DataCell(
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 180),
                              child: Text(
                                r.hospitalName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DataCell(Text(r.urgency.label)),
                          DataCell(Text(r.status.label)),
                          DataCell(Text(formatDateTime(r.expiresAt))),
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (r.verified)
                                  Icon(
                                    Icons.verified,
                                    size: 20,
                                    color: theme.colorScheme.primary,
                                    semanticLabel: 'Verified',
                                  ),
                                if (r.flagged)
                                  Icon(
                                    Icons.flag,
                                    size: 20,
                                    color: theme.colorScheme.error,
                                    semanticLabel: 'Flagged',
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Tap a row to verify, flag or close it. Showing the '
                '${FirestoreAdminRepository.recentLimit} most recent requests.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        );
      }(),
      AsyncError() => const EmptyState(
        icon: Icons.cloud_off,
        title: 'Could not load requests',
        message:
            'Check your connection, and that the latest rules are published.',
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

enum _Action { verify, flag, fulfil, cancel }

class _ReportsTab extends ConsumerWidget {
  const _ReportsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byId = {
      for (final r
          in ref.watch(adminRequestsProvider).value ?? <BloodRequest>[])
        r.id: r,
    };
    return switch (ref.watch(openReportsProvider)) {
      AsyncData(value: final List<RequestReport> reports)
          when reports.isEmpty =>
        const EmptyState(
          icon: Icons.task_alt,
          title: 'No open reports',
          message: 'Reports from users appear here.',
        ),
      AsyncData(value: final List<RequestReport> reports) => ListView(
        children: [
          for (final rep in reports)
            ListTile(
              key: ValueKey('report-${rep.id}'),
              leading: const Icon(Icons.report_outlined),
              title: Text(rep.reason.title),
              subtitle: Text(switch (byId[rep.requestId]) {
                final r? =>
                  '${r.bloodGroup.label} at ${r.hospitalName} · ${r.status.label}'
                      '${r.flagged ? ' · flagged' : ''}',
                null => 'Request ${rep.requestId}',
              }),
              trailing: TextButton(
                onPressed: () => _run(
                  context,
                  () => ref.read(adminRepositoryProvider).resolveReport(rep.id),
                  'Report resolved.',
                ),
                child: const Text('Resolve'),
              ),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'To act on a report, find the request under Requests and flag '
              'or cancel it, then resolve the report.',
            ),
          ),
        ],
      ),
      AsyncError() => const EmptyState(
        icon: Icons.cloud_off,
        title: 'Could not load reports',
        message:
            'Check your connection, and that the latest rules are published.',
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
