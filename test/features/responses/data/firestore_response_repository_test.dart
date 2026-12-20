import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/data/firestore_response_repository.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreResponseRepository repo;

  final request = BloodRequest(
    id: 'r1',
    requesterUid: 'req',
    bloodGroup: BloodGroup.aPositive,
    units: 2,
    hospitalId: 'h',
    hospitalName: 'PIMS',
    urgency: Urgency.critical,
    status: RequestStatus.open,
    verified: false,
    createdAt: DateTime(2026, 12, 20),
    expiresAt: DateTime(2030),
    location: const GeoCoord(33.70227, 73.05253),
  );

  const donorCard = ContactCard(name: 'Sara', phone: '+923001234567');
  const requesterCard = ContactCard(name: 'Ali', phone: '+923331112222');

  Future<DonorResponse> offered() async {
    await repo.offer(
      request: request,
      donorUid: 'd1',
      donorName: 'Sara',
      bloodGroup: BloodGroup.oNegative,
      band: DistanceBand.from5to10,
      myContact: donorCard,
    );
    return (await repo.watchResponse('r1', 'd1').first)!;
  }

  Future<Map<String, dynamic>> rawDoc() async =>
      (await db.doc('requests/r1/responses/d1').get()).data()!;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreResponseRepository(db);
  });

  test('offer writes the response and the donor contact together', () async {
    final r = await offered();
    final data = await rawDoc();
    expect(data.keys.toSet(), {
      'donorUid',
      'donorName',
      'bloodGroup',
      'offerBand',
      'status',
      'liveBand',
      'etaMinutes',
      'cancelledBy',
      'counted',
      'createdAt',
      'updatedAt',
    });
    expect(data['donorUid'], 'd1');
    expect(data['bloodGroup'], 'O-');
    expect(data['offerBand'], 'from5to10');
    expect(data['status'], 'offered');
    expect(data['counted'], isFalse);
    expect(
      (await db.doc('requests/r1/responses/d1/contacts/d1').get()).data(),
      {'name': 'Sara', 'phone': '+923001234567'},
    );
    expect(r.status, ResponseStatus.offered);
    expect(r.offerBand, DistanceBand.from5to10);
  });

  test('confirm adds the requester contact', () async {
    final r = await offered();
    await repo.confirm(r, requesterUid: 'req', myContact: requesterCard);
    expect((await rawDoc())['status'], 'confirmed');
    expect(
      (await db.doc('requests/r1/responses/d1/contacts/req').get()).data(),
      {'name': 'Ali', 'phone': '+923331112222'},
    );
    final card = await repo.watchContact('r1', 'd1', 'req').first;
    expect(card?.phone, '+923331112222');
  });

  test('progress, arrival and donation', () async {
    var r = await offered();
    await repo.confirm(r, requesterUid: 'req', myContact: requesterCard);
    r = (await repo.watchResponse('r1', 'd1').first)!;
    await repo.setStatus(r, ResponseStatus.enRoute);
    r = (await repo.watchResponse('r1', 'd1').first)!;
    expect((await rawDoc())['status'], 'en_route');
    expect(r.status, ResponseStatus.enRoute);

    await repo.updateProgress(r, band: DistanceBand.from2to5, etaMinutes: 8);
    var data = await rawDoc();
    expect(data['liveBand'], 'from2to5');
    expect(data['etaMinutes'], 8);
    r = (await repo.watchResponse('r1', 'd1').first)!;
    expect(r.liveBand, DistanceBand.from2to5);
    expect(r.etaMinutes, 8);

    await repo.setStatus(r, ResponseStatus.arrived);
    data = await rawDoc();
    expect(data['status'], 'arrived');
    expect(data['liveBand'], isNull);
    expect(data['etaMinutes'], isNull);
  });

  test('decline and cancel record who did it', () async {
    final r = await offered();
    await repo.cancel(r, Side.donor);
    final data = await rawDoc();
    expect(data['status'], 'cancelled');
    expect(data['cancelledBy'], 'donor');

    await repo.decline(r);
    expect((await rawDoc())['status'], 'declined');
  });

  test('counting a donation updates the response and the profile', () async {
    await db.doc('users/d1').set({'displayName': 'Sara', 'role': 'donor'});
    var r = await offered();
    await repo.confirm(r, requesterUid: 'req', myContact: requesterCard);
    r = (await repo.watchResponse('r1', 'd1').first)!;
    await repo.setStatus(r, ResponseStatus.donated);
    r = (await repo.watchResponse('r1', 'd1').first)!;

    await repo.countDonation(r, critical: true);

    expect((await rawDoc())['counted'], isTrue);
    final user = (await db.doc('users/d1').get()).data()!;
    expect(user['donationCount'], 1);
    expect(user['criticalCount'], 1);
    expect(user['lastCountedRequestId'], 'r1');
    expect(user['lastDonationAt'], isA<Timestamp>());
  });

  test(
    'responses stream for the requester; malformed ones are skipped',
    () async {
      await offered();
      await db.doc('requests/r1/responses/broken').set({'status': 'nonsense'});
      final all = await repo.watchResponses('r1').first;
      expect([for (final r in all) r.donorUid], ['d1']);
    },
  );

  test('a missing contact is null', () async {
    expect(await repo.watchContact('r1', 'd1', 'req').first, isNull);
  });
}
