import 'package:bloodlink/features/auth/data/firebase_auth_repository.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/auth/domain/auth_failure.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

class FakeGoogleTokens implements GoogleIdTokenSource {
  FakeGoogleTokens(this.token);
  final String? token;
  bool signedOut = false;

  @override
  Future<String?> obtainIdToken() async => token;

  @override
  Future<void> signOut() async => signedOut = true;
}

void main() {
  late MockFirebaseAuth auth;

  FirebaseAuthRepository repo({String? googleToken = 'id-token'}) =>
      FirebaseAuthRepository(auth, FakeGoogleTokens(googleToken));

  setUp(() => auth = MockFirebaseAuth());

  test('email sign-up then sign-in emits the user', () async {
    final r = repo();
    await r.signUpWithEmail('donor@example.com', 'secret123');
    expect(r.currentUser?.email, 'donor@example.com');
    await expectLater(
      r.authStateChanges(),
      emitsThrough(
        isA<AppUser>().having((u) => u.email, 'email', 'donor@example.com'),
      ),
    );
  });

  test('wrong credentials become a friendly AuthFailure', () async {
    whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'invalid-credential'));

    await expectLater(
      repo().signInWithEmail('a@b.com', 'nope'),
      throwsA(
        isA<AuthFailure>().having(
          (f) => f.message,
          'message',
          'Email or password is incorrect.',
        ),
      ),
    );
  });

  test('unknown error codes still give a readable message', () {
    expect(
      AuthFailure.fromCode('something-new').message,
      'Something went wrong. Please try again.',
    );
  });

  test('Google sign-in signs in to Firebase with the ID token', () async {
    final user = await repo().signInWithGoogle();
    expect(user, isNotNull);
    expect(auth.currentUser, isNotNull);
  });

  test('cancelling the Google account picker returns null quietly', () async {
    final user = await repo(googleToken: null).signInWithGoogle();
    expect(user, isNull);
    expect(auth.currentUser, isNull);
  });

  test('sign-out also signs out of Google', () async {
    final tokens = FakeGoogleTokens('t');
    final r = FirebaseAuthRepository(auth, tokens);
    await r.signInWithGoogle();
    await r.signOut();
    expect(auth.currentUser, isNull);
    expect(tokens.signedOut, isTrue);
  });
}
