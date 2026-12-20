import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/domain/response_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FirestoreResponseRepository implements ResponseRepository {
  FirestoreResponseRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _responses(String requestId) =>
      _db.collection('requests').doc(requestId).collection('responses');

  DocumentReference<Map<String, dynamic>> _response(DonorResponse r) =>
      _responses(r.requestId).doc(r.donorUid);

  DocumentReference<Map<String, dynamic>> _contact(
    String requestId,
    String donorUid,
    String ofUid,
  ) => _responses(requestId).doc(donorUid).collection('contacts').doc(ofUid);

  static DistanceBand? _band(Object? name) {
    for (final b in DistanceBand.values) {
      if (b.name == name) return b;
    }
    return null;
  }

  static DonorResponse? _fromDoc(
    String requestId,
    String id,
    Map<String, dynamic>? d,
  ) {
    if (d == null) return null;
    final status = ResponseStatus.fromWire(d['status'] as String?);
    final group = BloodGroup.fromLabel(d['bloodGroup'] as String?);
    final offerBand = _band(d['offerBand']);
    final name = d['donorName'];
    if (status == null ||
        group == null ||
        offerBand == null ||
        name is! String) {
      return null;
    }
    final eta = d['etaMinutes'];
    return DonorResponse(
      requestId: requestId,
      donorUid: id,
      donorName: name,
      bloodGroup: group,
      offerBand: offerBand,
      status: status,
      liveBand: _band(d['liveBand']),
      etaMinutes: eta is int ? eta : null,
      cancelledBy: switch (d['cancelledBy']) {
        'donor' => Side.donor,
        'requester' => Side.requester,
        _ => null,
      },
      counted: d['counted'] == true,
      // Null until the server confirms a fresh write.
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  static Map<String, Object?> _card(ContactCard c) => {
    'name': c.name,
    'phone': c.phone,
  };

  Map<String, Object?> _change(Map<String, Object?> fields) => {
    ...fields,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  @override
  Stream<List<DonorResponse>> watchResponses(String requestId) =>
      _responses(requestId).snapshots().map(
        (snap) => [
          for (final doc in snap.docs) ?_fromDoc(requestId, doc.id, doc.data()),
        ],
      );

  @override
  Stream<DonorResponse?> watchResponse(String requestId, String donorUid) =>
      _responses(requestId)
          .doc(donorUid)
          .snapshots()
          .map((s) => _fromDoc(requestId, s.id, s.data()));

  @override
  Stream<ContactCard?> watchContact(
    String requestId,
    String donorUid,
    String ofUid,
  ) => _contact(requestId, donorUid, ofUid)
      .snapshots()
      .map((s) {
        final d = s.data();
        final name = d?['name'];
        final phone = d?['phone'];
        return name is String && phone is String
            ? ContactCard(name: name, phone: phone)
            : null;
      })
      // Before confirmation the rules refuse the read: that just means
      // "not shared yet".
      .handleError((Object _) {}, test: (e) => e is FirebaseException);

  @override
  Future<void> offer({
    required BloodRequest request,
    required String donorUid,
    required String donorName,
    required BloodGroup bloodGroup,
    required DistanceBand band,
    required ContactCard myContact,
  }) async {
    final ref = _responses(request.id).doc(donorUid);
    await (_db.batch()
          ..set(ref, {
            'donorUid': donorUid,
            'donorName': donorName,
            'bloodGroup': bloodGroup.label,
            'offerBand': band.name,
            'status': ResponseStatus.offered.wire,
            'liveBand': null,
            'etaMinutes': null,
            'cancelledBy': null,
            'counted': false,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          })
          ..set(_contact(request.id, donorUid, donorUid), _card(myContact)))
        .commit();
  }

  @override
  Future<void> confirm(
    DonorResponse r, {
    required String requesterUid,
    required ContactCard myContact,
  }) async {
    await (_db.batch()
          ..update(
            _response(r),
            _change({'status': ResponseStatus.confirmed.wire}),
          )
          ..set(
            _contact(r.requestId, r.donorUid, requesterUid),
            _card(myContact),
          ))
        .commit();
  }

  @override
  Future<void> decline(DonorResponse r) =>
      _response(r).update(_change({'status': ResponseStatus.declined.wire}));

  @override
  Future<void> setStatus(DonorResponse r, ResponseStatus to) => _response(r)
      .update(
        _change({
          'status': to.wire,
          if (to != ResponseStatus.enRoute) ...{
            'liveBand': null,
            'etaMinutes': null,
          },
        }),
      );

  @override
  Future<void> updateProgress(
    DonorResponse r, {
    required DistanceBand band,
    required int etaMinutes,
  }) =>
      _response(r)
          .update(_change({'liveBand': band.name, 'etaMinutes': etaMinutes}));

  @override
  Future<void> cancel(DonorResponse r, Side by) => _response(r).update(
    _change({
      'status': ResponseStatus.cancelled.wire,
      'cancelledBy': by.name,
      'liveBand': null,
      'etaMinutes': null,
    }),
  );

  @override
  Future<void> countDonation(DonorResponse r, {required bool critical}) async {
    await (_db.batch()
          ..update(_response(r), _change({'counted': true}))
          ..update(_db.collection('users').doc(r.donorUid), {
            'donationCount': FieldValue.increment(1),
            'criticalCount': FieldValue.increment(critical ? 1 : 0),
            'lastDonationAt': FieldValue.serverTimestamp(),
            'lastCountedRequestId': r.requestId,
            'updatedAt': FieldValue.serverTimestamp(),
          }))
        .commit();
  }
}

final responseRepositoryProvider = Provider<ResponseRepository>(
  (ref) => FirestoreResponseRepository(FirebaseFirestore.instance),
);
