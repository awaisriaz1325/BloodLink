import 'package:bloodlink/features/profile/domain/user_profile.dart';

abstract interface class ProfileRepository {
  /// Emits null while the user has not finished setup.
  Stream<UserProfile?> watchProfile(String uid);

  /// Saves the profile and the private contact details together.
  /// [phone] must already be normalised (`+923XXXXXXXXX`).
  Future<void> saveProfile(
    UserProfile profile, {
    required String phone,
    String? email,
  });

  /// The user's own private phone number, or null if none is saved.
  Future<String?> readPhone(String uid);

  /// Turns the donor's "available to donate" switch on or off.
  Future<void> setAvailability(String uid, {required bool available});
}
