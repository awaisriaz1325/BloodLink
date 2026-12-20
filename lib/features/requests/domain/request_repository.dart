import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';

abstract interface class RequestRepository {
  /// All requests with status `open` (expired ones are filtered by the
  /// caller with [BloodRequest.feed], using the current time).
  Stream<List<BloodRequest>> watchOpenRequests();

  Stream<BloodRequest?> watchRequest(String id);

  /// The id of [uid]'s open request, or null if they have none.
  Stream<String?> watchMyOpenRequestId(String uid);

  /// Creates the request and its one-per-person lock together. Returns the
  /// new request id.
  Future<String> create(NewRequest request);

  /// Moves an open request to [status] and releases the owner's lock.
  Future<void> close(BloodRequest request, RequestStatus status);

  /// Removes [uid]'s lock when the request it points to no longer exists.
  Future<void> clearStaleLock(String uid);

  /// Requests whose hospital lies within [radiusKm] of [center], in any
  /// status. Callers filter by status and deadline.
  Stream<List<BloodRequest>> watchNearby(GeoCoord center, double radiusKm);
}
