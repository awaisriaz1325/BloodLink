import 'package:bloodlink/features/profile/data/firestore_profile_repository.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreProfileRepository repo;

  final donor = UserProfile(
    uid: 'u1',
    displayName: 'Ayesha',
    role: UserRole.donor,
    bloodGroup: BloodGroup.oNegative,
    available: true,
    lastDonationAt: DateTime(2026, 6, 1),
  );

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreProfileRepository(db);
  });

  test('no document means setup is not finished', () async {
    expect(await repo.watchProfile('u1').first, isNull);
  });

  test('saved profile streams back with the same values', () async {
    await repo.saveProfile(donor, phone: '+923001234567', email: 'a@b.com');
    final profile = await repo.watchProfile('u1').first;

    expect(profile, isNotNull);
    expect(profile!.displayName, 'Ayesha');
    expect(profile.role, UserRole.donor);
    expect(profile.bloodGroup, BloodGroup.oNegative);
    expect(profile.available, isTrue);
    expect(profile.lastDonationAt, DateTime(2026, 6, 1));
  });

  test('phone is stored only in the private contact document', () async {
    await repo.saveProfile(donor, phone: '+923001234567', email: 'a@b.com');

    final user = await db.doc('users/u1').get();
    expect(user.data()!.containsKey('phone'), isFalse);
    expect(user.data()!['bloodGroup'], 'O-');
    expect(user.data()!['role'], 'donor');
    expect(user.data()!['createdAt'], isA<Timestamp>());

    final contact = await db.doc('users/u1/private/contact').get();
    expect(contact.data(), {'phone': '+923001234567', 'email': 'a@b.com'});
  });

  test('saving again keeps the original createdAt', () async {
    await repo.saveProfile(donor, phone: '+923001234567');
    final created = (await db.doc('users/u1').get()).data()!['createdAt'];

    await repo.saveProfile(
      const UserProfile(
        uid: 'u1',
        displayName: 'Ayesha K',
        role: UserRole.both,
      ),
      phone: '+923001234567',
    );
    final after = (await db.doc('users/u1').get()).data()!;
    expect(after['createdAt'], created);
    expect(after['displayName'], 'Ayesha K');
  });

  test('requester-only profile stores no donor fields', () async {
    await repo.saveProfile(
      const UserProfile(
        uid: 'u2',
        displayName: 'Bilal',
        role: UserRole.requester,
        bloodGroup: BloodGroup.aPositive,
        available: true,
      ),
      phone: '+923001234567',
    );
    final data = (await db.doc('users/u2').get()).data()!;
    expect(data['bloodGroup'], isNull);
    expect(data['available'], isFalse);
    expect(data['lastDonationAt'], isNull);
  });

  test('a document with an unknown role is treated as unfinished', () async {
    await db.doc('users/u3').set({'displayName': 'X', 'role': 'admin'});
    expect(await repo.watchProfile('u3').first, isNull);
  });

  test('availability can be switched without touching other fields', () async {
    await repo.saveProfile(donor, phone: '+923001234567');
    await repo.setAvailability('u1', available: false);

    final profile = await repo.watchProfile('u1').first;
    expect(profile!.available, isFalse);
    expect(profile.bloodGroup, BloodGroup.oNegative);
  });

  test('donation counts map, defaulting to 0', () async {
    await db.doc('users/u1').set({
      'displayName': 'Ayesha',
      'role': 'donor',
      'bloodGroup': 'O-',
      'available': true,
      'donationCount': 4,
      'criticalCount': 1,
    });
    final p = (await repo.watchProfile('u1').first)!;
    expect(p.donationCount, 4);
    expect(p.criticalCount, 1);

    await db.doc('users/u2').set({'displayName': 'Bilal', 'role': 'donor'});
    final q = (await repo.watchProfile('u2').first)!;
    expect(q.donationCount, 0);
    expect(q.criticalCount, 0);
  });

  test('readPhone returns the private number', () async {
    await repo.saveProfile(donor, phone: '+923001234567');
    expect(await repo.readPhone('u1'), '+923001234567');
    expect(await repo.readPhone('nobody'), isNull);
  });

  test(
    'the admin flag set in the console is read, and never written',
    () async {
      await db.doc('users/u9').set({
        'displayName': 'Admin',
        'role': 'donor',
        'bloodGroup': 'O+',
        'available': true,
        'admin': true,
      });
      final p = await repo.watchProfile('u9').first;
      expect(p!.isAdmin, isTrue);

      await repo.saveProfile(
        const UserProfile(
          uid: 'u9',
          displayName: 'Admin Ali',
          role: UserRole.donor,
          bloodGroup: BloodGroup.oPositive,
          available: true,
        ),
        phone: '+923001234567',
      );
      expect((await db.doc('users/u9').get()).data()!['admin'], isTrue);
      expect((await repo.watchProfile('u1').first), isNull);
    },
  );

  test('profiles without the flag are not admins', () async {
    await repo.saveProfile(donor, phone: '+923001234567');
    expect((await repo.watchProfile('u1').first)!.isAdmin, isFalse);
  });
}
