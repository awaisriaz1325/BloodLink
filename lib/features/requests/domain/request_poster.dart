import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/domain/request_repository.dart';

sealed class PostOutcome {
  const PostOutcome();
}

class Posted extends PostOutcome {
  const Posted(this.id);
  final String id;
}

/// The same request is already open, e.g. it went out before a restart.
class AlreadySent extends PostOutcome {
  const AlreadySent(this.id);
  final String id;
}

/// A different request of this person is still open.
class AlreadyOpen extends PostOutcome {
  const AlreadyOpen(this.existing);
  final BloodRequest existing;
}

/// Posts a request with the one-open-request checks. Shared by the form
/// and the offline queue so both behave the same.
class RequestPoster {
  const RequestPoster(this._repo);

  final RequestRepository _repo;

  static bool _same(BloodRequest open, NewRequest r) =>
      open.hospitalId == r.hospitalId &&
      open.bloodGroup == r.bloodGroup &&
      open.units == r.units &&
      open.urgency == r.urgency;

  Future<PostOutcome> post(NewRequest r, {required DateTime now}) async {
    final existingId = await _repo.watchMyOpenRequestId(r.requesterUid).first;
    if (existingId != null) {
      final existing = await _repo.watchRequest(existingId).first;
      // Gone, or closed by an admin: the lock is stale.
      if (existing == null || existing.status != RequestStatus.open) {
        await _repo.clearStaleLock(r.requesterUid);
      } else if (existing.isLapsedAt(now)) {
        await _repo.close(existing, RequestStatus.expired);
      } else if (_same(existing, r)) {
        return AlreadySent(existing.id);
      } else {
        return AlreadyOpen(existing);
      }
    }
    return Posted(await _repo.create(r));
  }
}
