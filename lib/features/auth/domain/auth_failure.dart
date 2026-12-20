/// A sign-in problem with a message that is safe to show to the user.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  /// Maps Firebase Auth error codes to plain-language messages.
  factory AuthFailure.fromCode(String code) => AuthFailure(switch (code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'Email or password is incorrect.',
    'invalid-email' => 'That email address does not look right.',
    'email-already-in-use' =>
      'An account already exists for that email. Try signing in.',
    'weak-password' => 'Use a password with at least 6 characters.',
    'user-disabled' => 'This account has been disabled.',
    'too-many-requests' => 'Too many attempts. Wait a minute and try again.',
    'network-request-failed' => 'No internet connection. Check and try again.',
    'account-exists-with-different-credential' =>
      'This email is already used with another sign-in method.',
    _ => 'Something went wrong. Please try again.',
  });

  final String message;

  @override
  String toString() => 'AuthFailure: $message';
}
