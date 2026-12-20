import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final openRequestsProvider = StreamProvider<List<BloodRequest>>(
  (ref) => ref.watch(requestRepositoryProvider).watchOpenRequests(),
);

/// Live, sorted feed that also drops requests as their deadline passes.
final requestFeedProvider = Provider<AsyncValue<List<BloodRequest>>>((ref) {
  final now = ref.watch(nowProvider);
  return ref
      .watch(openRequestsProvider)
      .whenData((all) => BloodRequest.feed(all, now: now));
});

final requestProvider = StreamProvider.family<BloodRequest?, String>(
  (ref, id) => ref.watch(requestRepositoryProvider).watchRequest(id),
);

final myOpenRequestIdProvider = StreamProvider.family<String?, String>(
  (ref, uid) => ref.watch(requestRepositoryProvider).watchMyOpenRequestId(uid),
);

/// Requests whose hospital is within a radius of a point (any status).
final nearbyRequestsProvider =
    StreamProvider.family<
      List<BloodRequest>,
      ({GeoCoord center, double radiusKm})
    >(
      (ref, q) => ref
          .watch(requestRepositoryProvider)
          .watchNearby(q.center, q.radiusKm),
    );
