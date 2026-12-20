import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/profile_repository.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  @override
  Stream<UserProfile?> watchProfile(String uid) =>
      _userDoc(uid).snapshots().map((snap) => _fromData(uid, snap.data()));

  static UserProfile? _fromData(String uid, Map<String, dynamic>? data) {
    if (data == null) return null;
    final role = UserRole.fromName(data['role'] as String?);
    final name = data['displayName'];
    if (role == null || name is! String) return null;
    return UserProfile(
      uid: uid,
      displayName: name,
      role: role,
      bloodGroup: BloodGroup.fromLabel(data['bloodGroup'] as String?),
      available: data['available'] == true,
      lastDonationAt: (data['lastDonationAt'] as Timestamp?)?.toDate(),
      donationCount: data['donationCount'] is int
          ? data['donationCount'] as int
          : 0,
      criticalCount: data['criticalCount'] is int
          ? data['criticalCount'] as int
          : 0,
      isAdmin: data['admin'] == true,
    );
  }

  @override
  Future<void> saveProfile(
    UserProfile profile, {
    required String phone,
    String? email,
  }) async {
    final userRef = _userDoc(profile.uid);
    final exists = (await userRef.get()).exists;
    final donor = profile.role.includesDonor;

    final data = <String, Object?>{
      'displayName': profile.displayName.trim(),
      'role': profile.role.name,
      'bloodGroup': donor ? profile.bloodGroup?.label : null,
      'available': donor && profile.available,
      'lastDonationAt': donor && profile.lastDonationAt != null
          ? Timestamp.fromDate(profile.lastDonationAt!)
          : null,
      'updatedAt': FieldValue.serverTimestamp(),
      if (!exists) 'createdAt': FieldValue.serverTimestamp(),
    };

    final batch = _db.batch()
      ..set(userRef, data, SetOptions(merge: true))
      ..set(userRef.collection('private').doc('contact'), {
        'phone': phone,
        'email': ?email,
      });
    await batch.commit();
  }

  @override
  Future<String?> readPhone(String uid) async {
    final snap = await _userDoc(uid).collection('private').doc('contact').get();
    final phone = snap.data()?['phone'];
    return phone is String ? phone : null;
  }

  @override
  Future<void> setAvailability(String uid, {required bool available}) =>
      _userDoc(uid).update({
        'available': available,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => FirestoreProfileRepository(FirebaseFirestore.instance),
);
