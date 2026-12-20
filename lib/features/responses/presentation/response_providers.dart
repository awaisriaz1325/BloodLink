import 'package:bloodlink/app/session/session_providers.dart';
import 'package:bloodlink/core/storage/local_settings.dart';
import 'package:bloodlink/features/responses/data/firestore_response_repository.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Requests this donor offered on. Kept on the phone so an active trip is
/// picked up again after a restart, without a collection-group query.
class OfferedRequestsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.watch(localSettingsProvider).offeredRequestIds;

  Future<void> add(String requestId) async {
    await ref.read(localSettingsProvider).addOfferedRequest(requestId);
    state = {...state, requestId};
  }

  Future<void> remove(String requestId) async {
    await ref.read(localSettingsProvider).removeOfferedRequest(requestId);
    state = {...state}..remove(requestId);
  }
}

final offeredRequestIdsProvider =
    NotifierProvider<OfferedRequestsController, Set<String>>(
      OfferedRequestsController.new,
    );

/// Requests hidden from "For me" with "Not for me".
class DismissedRequestsController extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.watch(localSettingsProvider).dismissedRequestIds;

  Future<void> dismiss(String requestId) async {
    await ref.read(localSettingsProvider).dismissRequest(requestId);
    state = {...state, requestId};
  }
}

final dismissedRequestIdsProvider =
    NotifierProvider<DismissedRequestsController, Set<String>>(
      DismissedRequestsController.new,
    );

/// The signed-in donor's own response on a request, if any.
final myResponseProvider = StreamProvider.family<DonorResponse?, String>((
  ref,
  requestId,
) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(responseRepositoryProvider).watchResponse(requestId, uid);
});

/// Every offer of this donor that is loaded, newest state first.
final myOfferedResponsesProvider = Provider<List<DonorResponse>>((ref) {
  return [
    for (final id in ref.watch(offeredRequestIdsProvider))
      ?ref.watch(myResponseProvider(id)).value,
  ];
});

/// Confirmed trips that are not finished yet.
final myActiveTripsProvider = Provider<List<DonorResponse>>(
  (ref) => [
    for (final r in ref.watch(myOfferedResponsesProvider))
      if (r.isActive) r,
  ],
);

/// A card one side shared on a response; null while hidden.
final contactProvider =
    StreamProvider.family<
      ContactCard?,
      ({String requestId, String donorUid, String ofUid})
    >(
      (ref, key) => ref
          .watch(responseRepositoryProvider)
          .watchContact(key.requestId, key.donorUid, key.ofUid),
    );
