import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/data/firestore_request_repository.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreRequestRepository repo;
  final deadline = DateTime(2030, 1, 1, 12);

  const holyFamily = GeoCoord(33.64072, 73.05698);
  const pims = GeoCoord(33.70227, 73.05253);
  const farNorth = GeoCoord(33.9105, 73.05698);

  NewRequest newRequest([String uid = 'u1', GeoCoord at = holyFamily]) =>
      NewRequest(
        requesterUid: uid,
        location: at,
        bloodGroup: BloodGroup.aPositive,
        units: 2,
        hospitalId: 'rawalpindi-holy-family-hospital',
        hospitalName: 'Holy Family Hospital',
        urgency: Urgency.critical,
        expiresAt: deadline,
      );

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreRequestRepository(db);
  });

  test('create writes the request and the owner lock together', () async {
    final id = await repo.create(newRequest());

    final data = (await db.doc('requests/$id').get()).data()!;
    expect(data['requesterUid'], 'u1');
    expect(data['bloodGroup'], 'A+');
    expect(data['units'], 2);
    expect(data['urgency'], 'critical');
    expect(data['status'], 'open');
    expect(data['verified'], isFalse);
    expect((data['expiresAt'] as Timestamp).toDate(), deadline);
    expect(data.keys, isNot(contains('phone')));

    final lock = (await db.doc('requestLocks/u1').get()).data()!;
    expect(lock['requestId'], id);
    expect(await repo.watchMyOpenRequestId('u1').first, id);
  });

  test('open requests stream back as models', () async {
    final id = await repo.create(newRequest());
    final open = await repo.watchOpenRequests().first;

    expect(open.single.id, id);
    expect(open.single.hospitalName, 'Holy Family Hospital');
    expect(open.single.urgency, Urgency.critical);
    expect((await repo.watchRequest(id).first)?.units, 2);
  });

  test('closing updates the status and releases the lock', () async {
    final id = await repo.create(newRequest());
    final request = (await repo.watchRequest(id).first)!;

    await repo.close(request, RequestStatus.fulfilled);

    expect((await db.doc('requests/$id').get()).data()!['status'], 'fulfilled');
    expect((await db.doc('requestLocks/u1').get()).exists, isFalse);
    expect(await repo.watchOpenRequests().first, isEmpty);
    expect(await repo.watchMyOpenRequestId('u1').first, isNull);
  });

  test('malformed documents are skipped, not crashed on', () async {
    await db.doc('requests/bad').set({'status': 'open', 'units': 'two'});
    await repo.create(newRequest());
    expect(await repo.watchOpenRequests().first, hasLength(1));
    expect(await repo.watchRequest('bad').first, isNull);
  });

  group('location', () {
    test('create stores the hospital as geo {geohash, geopoint}', () async {
      final id = await repo.create(newRequest());
      final geo = (await db.doc('requests/$id').get()).data()!['geo'] as Map;
      const point = GeoPoint(33.64072, 73.05698);
      expect(geo['geopoint'], point);
      expect(geo['geohash'], const GeoFirePoint(point).geohash);
      expect(geo.keys, unorderedEquals(['geohash', 'geopoint']));
      expect((await repo.watchRequest(id).first)!.location, holyFamily);
    });

    test(
      'a request from before Phase 3 has no location but still loads',
      () async {
        await db.doc('requests/old').set({
          'requesterUid': 'u9',
          'bloodGroup': 'B+',
          'units': 1,
          'hospitalId': 'x',
          'hospitalName': 'Old',
          'urgency': 'high',
          'status': 'open',
          'verified': false,
          'expiresAt': Timestamp.fromDate(deadline),
          'createdAt': Timestamp.fromDate(DateTime(2026, 12, 20)),
        });
        final old = (await repo.watchOpenRequests().first).single;
        expect(old.id, 'old');
        expect(old.location, isNull);
      },
    );

    test('watchNearby returns requests inside the radius only', () async {
      final near = await repo.create(newRequest('u1', holyFamily));
      await repo.create(newRequest('u2', farNorth));
      final found = await repo.watchNearby(pims, 10).first;
      expect([for (final r in found) r.id], [near]);
    });
  });
}
