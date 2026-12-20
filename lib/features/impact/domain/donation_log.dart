import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One counted donation, remembered on this phone.
class DonationEntry {
  const DonationEntry({
    required this.requestId,
    required this.hospital,
    required this.donatedAt,
    required this.critical,
  });

  final String requestId;
  final String hospital;
  final DateTime donatedAt;
  final bool critical;
}

/// The donor's donation history in SQLite.
abstract interface class DonationLogStore {
  /// Ignored if [entry]'s request is already logged.
  Future<void> record(DonationEntry entry);

  /// Newest first.
  Future<List<DonationEntry>> all();
}

/// Overridden in `main()` with the SQLite store, and in tests with a fake.
final donationLogStoreProvider = Provider<DonationLogStore>(
  (ref) => throw UnimplementedError('donationLogStoreProvider'),
);

final donationHistoryProvider = FutureProvider<List<DonationEntry>>(
  (ref) => ref.watch(donationLogStoreProvider).all(),
);
