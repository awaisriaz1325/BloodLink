import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/auth/domain/auth_failure.dart';
import 'package:bloodlink/features/auth/domain/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Gets a Google ID token from the device's account picker.
abstract interface class GoogleIdTokenSource {
  /// Null when the user cancels.
  Future<String?> obtainIdToken();

  Future<void> signOut();
}

/// [GoogleIdTokenSource] using the google_sign_in plugin. On Android the
/// web client ID is read from google-services.json, so `initialize()` in
/// `main()` needs no IDs.
class PluginGoogleIdTokenSource implements GoogleIdTokenSource {
  const PluginGoogleIdTokenSource();

  @override
  Future<String?> obtainIdToken() async {
    try {
      final account = await GoogleSignIn.instance.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      // Note: a misconfigured SHA-1 can also surface as `canceled` on
      // Android (see google_sign_in_android README), so it is logged.
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw const AuthFailure('Google sign-in failed. Please try again.');
    }
  }

  @override
  Future<void> signOut() => GoogleSignIn.instance.signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._google);

  final FirebaseAuth _auth;
  final GoogleIdTokenSource _google;

  static AppUser? _toAppUser(User? user) => user == null
      ? null
      : AppUser(
          uid: user.uid,
          email: user.email,
          displayName: user.displayName,
        );

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code);
    }
  }

  @override
  Stream<AppUser?> authStateChanges() =>
      _auth.authStateChanges().map(_toAppUser);

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Future<void> signInWithEmail(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<void> signUpWithEmail(String email, String password) => _guard(
    () => _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<AppUser?> signInWithGoogle() async {
    final idToken = await _google.obtainIdToken();
    if (idToken == null) return null;
    final result = await _guard(
      () => _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      ),
    );
    return _toAppUser(result.user);
  }

  @override
  Future<void> signOut() async {
    await _google.signOut();
    await _auth.signOut();
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(
    FirebaseAuth.instance,
    const PluginGoogleIdTokenSource(),
  ),
);
