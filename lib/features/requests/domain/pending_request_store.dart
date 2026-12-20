import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A request saved on the phone while offline, waiting to be posted.
class PendingRequest {
  const PendingRequest({
    required this.id,
    required this.request,
    required this.createdAt,
  });

  final int id;
  final NewRequest request;
  final DateTime createdAt;
}

/// The offline queue. Only new requests go in it.
abstract interface class PendingRequestStore {
  /// Oldest first.
  Future<List<PendingRequest>> all();
  Future<int> add(NewRequest request, {required DateTime at});
  Future<void> remove(int id);
}

/// Overridden in `main()` with the SQLite store, and in tests with a fake.
final pendingRequestStoreProvider = Provider<PendingRequestStore>(
  (ref) => throw UnimplementedError('pendingRequestStoreProvider'),
);
