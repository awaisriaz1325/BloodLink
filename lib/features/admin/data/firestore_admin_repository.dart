import 'package:bloodlink/features/admin/domain/admin_repository.dart';
import 'package:bloodlink/features/admin/domain/report.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FirestoreAdminRepository implements AdminRepository {
  FirestoreAdminRepository(this._db);

  final FirebaseFirestore _db;

  /// Enough for a demo; older requests are history.
  static const int recentLimit = 200;

  @override
  Stream<List<BloodRequest>> watchRecentRequests() => _db
      .collection('requests')
      // A single-field order needs no composite index.
      .orderBy('createdAt', descending: true)
      .limit(recentLimit)
      .snapshots()
      .map(
        (snap) => [
          for (final doc in snap.docs)
            ?FirestoreRequestRepository.fromDoc(doc.id, doc.data()),
        ],
      );

  @override
  Future<void> moderate(
    String requestId, {
    bool? verified,
    bool? flagged,
    RequestStatus? status,
  }) => _db.collection('requests').doc(requestId).update({
    'verified': ?verified,
    'flagged': ?flagged,
    'status': ?status?.name,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  @override
  Stream<List<RequestReport>> watchOpenReports() => _db
      .collection('reports')
      .where('status', isEqualTo: 'open')
      .snapshots()
      .map(
        (snap) =>
            [for (final doc in snap.docs) ?_reportFrom(doc.id, doc.data())]
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  static RequestReport? _reportFrom(String id, Map<String, dynamic> d) {
    final reason = ReportReason.fromWire(d['reason'] as String?);
    final requestId = d['requestId'];
    final reporter = d['reporterUid'];
    if (reason == null || requestId is! String || reporter is! String) {
      return null;
    }
    return RequestReport(
      id: id,
      requestId: requestId,
      reporterUid: reporter,
      reason: reason,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  @override
  Future<void> resolveReport(String reportId) =>
      _db.collection('reports').doc(reportId).update({'status': 'resolved'});

  @override
  Future<void> report({
    required String requestId,
    required String reporterUid,
    required ReportReason reason,
  }) => _db
      .collection('reports')
      .doc(RequestReport.idFor(requestId, reporterUid))
      .set({
        'requestId': requestId,
        'reporterUid': reporterUid,
        'reason': reason.wire,
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => FirestoreAdminRepository(FirebaseFirestore.instance),
);
