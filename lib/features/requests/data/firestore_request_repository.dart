import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/domain/request_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FirestoreRequestRepository implements RequestRepository {
  FirestoreRequestRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('requests');

  DocumentReference<Map<String, dynamic>> _lock(String uid) =>
      _db.collection('requestLocks').doc(uid);

  /// Returns null for documents that do not have the expected shape.
  static BloodRequest? _fromDoc(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final group = BloodGroup.fromLabel(d['bloodGroup'] as String?);
    final urgency = Urgency.fromName(d['urgency'] as String?);
    final status = RequestStatus.fromName(d['status'] as String?);
    final units = d['units'];
    final expiresAt = d['expiresAt'];
    final requester = d['requesterUid'];
    if (group == null ||
        urgency == null ||
        status == null ||
        units is! int ||
        expiresAt is! Timestamp ||
        requester is! String) {
      return null;
    }
    return BloodRequest(
      id: id,
      requesterUid: requester,
      bloodGroup: group,
      units: units,
      hospitalId: d['hospitalId'] as String? ?? '',
      hospitalName: d['hospitalName'] as String? ?? 'Unknown hospital',
      urgency: urgency,
      status: status,
      verified: d['verified'] == true,
      // Null until the server confirms a fresh write.
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expiresAt: expiresAt.toDate(),
    );
  }

  @override
  Stream<List<BloodRequest>> watchOpenRequests() => _requests
      .where('status', isEqualTo: RequestStatus.open.name)
      .snapshots()
      .map(
        (snap) => [for (final doc in snap.docs) ?_fromDoc(doc.id, doc.data())],
      );

  @override
  Stream<BloodRequest?> watchRequest(String id) =>
      _requests.doc(id).snapshots().map((s) => _fromDoc(s.id, s.data()));

  @override
  Stream<String?> watchMyOpenRequestId(String uid) =>
      _lock(uid).snapshots().map((s) => s.data()?['requestId'] as String?);

  @override
  Future<String> create(NewRequest r) async {
    final ref = _requests.doc();
    final batch = _db.batch()
      ..set(ref, {
        'requesterUid': r.requesterUid,
        'bloodGroup': r.bloodGroup.label,
        'units': r.units,
        'hospitalId': r.hospitalId,
        'hospitalName': r.hospitalName,
        'urgency': r.urgency.name,
        'status': RequestStatus.open.name,
        'verified': false,
        'expiresAt': Timestamp.fromDate(r.expiresAt),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(_lock(r.requesterUid), {
        'requestId': ref.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    await batch.commit();
    return ref.id;
  }

  @override
  Future<void> close(BloodRequest request, RequestStatus status) async {
    assert(status != RequestStatus.open, 'close() needs a closed status');
    final batch = _db.batch()
      ..update(_requests.doc(request.id), {
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..delete(_lock(request.requesterUid));
    await batch.commit();
  }

  @override
  Future<void> clearStaleLock(String uid) => _lock(uid).delete();
}

final requestRepositoryProvider = Provider<RequestRepository>(
  (ref) => FirestoreRequestRepository(FirebaseFirestore.instance),
);
