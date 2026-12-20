import 'package:bloodlink/features/auth/domain/app_user.dart';

/// Sign-in operations. Methods throw [AuthFailure] with a user-facing
/// message when something goes wrong.
abstract interface class AuthRepository {
  Stream<AppUser?> authStateChanges();

  AppUser? get currentUser;

  Future<void> signInWithEmail(String email, String password);

  Future<void> signUpWithEmail(String email, String password);

  Future<void> sendPasswordReset(String email);

  /// Returns null when the user closes the Google account picker.
  Future<AppUser?> signInWithGoogle();

  Future<void> signOut();
}
