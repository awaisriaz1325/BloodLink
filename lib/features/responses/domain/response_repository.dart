import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';

/// Offers on a request, and the contact cards the two sides share.
abstract interface class ResponseRepository {
  /// Every offer on [requestId]. Readable by its requester only.
  Stream<List<DonorResponse>> watchResponses(String requestId);

  Stream<DonorResponse?> watchResponse(String requestId, String donorUid);

  /// The card [ofUid] shared on this response; null while hidden or absent.
  Stream<ContactCard?> watchContact(
    String requestId,
    String donorUid,
    String ofUid,
  );

  /// Offers to help. The donor's card is saved now and shown to the
  /// requester only once they confirm.
  Future<void> offer({
    required BloodRequest request,
    required String donorUid,
    required String donorName,
    required BloodGroup bloodGroup,
    required DistanceBand band,
    required ContactCard myContact,
  });

  /// The requester accepts this donor and shares their own card.
  Future<void> confirm(
    DonorResponse r, {
    required String requesterUid,
    required ContactCard myContact,
  });

  Future<void> decline(DonorResponse r);

  /// En route, arrived (donor) or donated (requester).
  Future<void> setStatus(DonorResponse r, ResponseStatus to);

  Future<void> updateProgress(
    DonorResponse r, {
    required DistanceBand band,
    required int etaMinutes,
  });

  Future<void> cancel(DonorResponse r, Side by);

  /// Adds this confirmed donation to the donor's own counts, once.
  Future<void> countDonation(DonorResponse r, {required bool critical});
}
