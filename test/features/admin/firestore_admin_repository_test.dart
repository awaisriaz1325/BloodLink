import 'package:bloodlink/features/admin/data/firestore_admin_repository.dart';
import 'package:bloodlink/features/admin/domain/report.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreAdminRepository repo;

  Future<void> seed(String id, {DateTime? created, String status = 'open'}) =>
      db.doc('requests/$id').set({
        'requesterUid': 'bob',
        'bloodGroup': 'O-',
        'units': 2,
        'hospitalId': 'h',
        'hospitalName': 'Holy Family Hospital',
        'urgency': 'critical',
        'status': status,
        'verified': false,
        'expiresAt': Timestamp.fromDate(DateTime(2030)),
        'createdAt': Timestamp.fromDate(created ?? DateTime(2026, 12, 20)),
      });

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreAdminRepository(db);
  });

  test('recent requests come in any status, newest first', () async {
    await seed('old', created: DateTime(2026, 12, 1), status: 'fulfilled');
    await seed('new', created: DateTime(2026, 12, 19));
    final list = await repo.watchRecentRequests().first;
    expect(list.map((r) => r.id), ['new', 'old']);
  });

  test('moderate writes only the fields given, plus updatedAt', () async {
    await seed('r1');
    await repo.moderate('r1', flagged: true);
    var d = (await db.doc('requests/r1').get()).data()!;
    expect(d['flagged'], isTrue);
    expect(d['verified'], isFalse);
    expect(d['status'], 'open');
    expect(d['updatedAt'], isNotNull);

    await repo.moderate('r1', verified: true, status: RequestStatus.fulfilled);
    d = (await db.doc('requests/r1').get()).data()!;
    expect(d['verified'], isTrue);
    expect(d['status'], 'fulfilled');
  });

  test('a report is stored under requestId_uid with the wire reason', () async {
    await repo.report(
      requestId: 'r1',
      reporterUid: 'carol',
      reason: ReportReason.contactInPost,
    );
    final d = (await db.doc('reports/r1_carol').get()).data()!;
    expect(d.keys.toSet(), {
      'requestId',
      'reporterUid',
      'reason',
      'status',
      'createdAt',
    });
    expect(d['reason'], 'contact_in_post');
    expect(d['status'], 'open');
  });

  test('open reports stream back; resolved ones drop out', () async {
    await repo.report(
      requestId: 'r1',
      reporterUid: 'carol',
      reason: ReportReason.fake,
    );
    await repo.report(
      requestId: 'r2',
      reporterUid: 'dan',
      reason: ReportReason.other,
    );
    await repo.resolveReport('r1_carol');
    final open = await repo.watchOpenReports().first;
    expect(open.map((r) => r.id), ['r2_dan']);
    expect(open.single.reason, ReportReason.other);
  });

  test('reasons round-trip through their stored value', () {
    for (final r in ReportReason.values) {
      expect(ReportReason.fromWire(r.wire), r);
    }
    expect(ReportReason.fromWire('nonsense'), isNull);
  });
}
