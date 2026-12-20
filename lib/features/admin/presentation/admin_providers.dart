import 'package:bloodlink/features/admin/data/firestore_admin_repository.dart';
import 'package:bloodlink/features/admin/domain/report.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final adminRequestsProvider = StreamProvider.autoDispose<List<BloodRequest>>(
  (ref) => ref.watch(adminRepositoryProvider).watchRecentRequests(),
);

final openReportsProvider = StreamProvider.autoDispose<List<RequestReport>>(
  (ref) => ref.watch(adminRepositoryProvider).watchOpenReports(),
);

/// Which rows the admin table shows.
enum AdminFilter {
  all('All'),
  open('Open'),
  unverified('Unverified'),
  flagged('Flagged');

  const AdminFilter(this.label);
  final String label;

  bool keeps(BloodRequest r) => switch (this) {
    all => true,
    open => r.status == RequestStatus.open,
    unverified => r.status == RequestStatus.open && !r.verified,
    flagged => r.flagged,
  };
}

/// Sortable columns of the admin table.
enum AdminSort { group, hospital, urgency, status, expires }

List<BloodRequest> sortRequests(
  Iterable<BloodRequest> rows,
  AdminSort by, {
  required bool ascending,
}) {
  int compare(BloodRequest a, BloodRequest b) => switch (by) {
    AdminSort.group => a.bloodGroup.index.compareTo(b.bloodGroup.index),
    AdminSort.hospital => a.hospitalName.toLowerCase().compareTo(
      b.hospitalName.toLowerCase(),
    ),
    AdminSort.urgency => a.urgency.index.compareTo(b.urgency.index),
    AdminSort.status => a.status.index.compareTo(b.status.index),
    AdminSort.expires => a.expiresAt.compareTo(b.expiresAt),
  };
  final list = rows.toList()..sort(compare);
  return ascending ? list : list.reversed.toList();
}
