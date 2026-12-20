import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/auth/domain/auth_failure.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _user = AppUser(uid: 'u1', email: 'ali@example.com', displayName: 'Ali');
const _profile = UserProfile(
  uid: 'u1',
  displayName: 'Ali',
  role: UserRole.donor,
  bloodGroup: BloodGroup.oNegative,
  available: true,
);

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

void main() {
  group('first launch', () {
    testWidgets('shows the intro, then sign-in, and remembers it', (
      tester,
    ) async {
      final settings = FakeLocalSettings();
      await pumpApp(tester, settings: settings);

      expect(find.text('Urgent requests, fast'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Your number stays private'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(settings.onboardingSeen, isTrue);
    });

    testWidgets('Skip jumps straight to sign-in', (tester) async {
      await pumpApp(tester, settings: FakeLocalSettings());
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    });
  });

  group('sign-in', () {
    testWidgets('returning signed-out user skips the intro', (tester) async {
      await pumpApp(tester);
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('empty form shows errors and calls nothing', (tester) async {
      final auth = FakeAuthRepository();
      await pumpApp(tester, auth: auth);
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('a failed sign-in shows the friendly message', (tester) async {
      final auth = FakeAuthRepository()
        ..failure = const AuthFailure('Email or password is incorrect.');
      await pumpApp(tester, auth: auth);
      await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'wrong1');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Email or password is incorrect.'), findsOneWidget);
    });

    testWidgets('cancelling Google sign-in shows no error', (tester) async {
      final auth = FakeAuthRepository();
      await pumpApp(tester, auth: auth);
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(auth.calls, ['google']);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.textContaining('wrong'), findsNothing);
    });

    testWidgets('create-account mode needs 6+ character passwords', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await pumpApp(tester, auth: auth);
      await tester.tap(find.text('New here? Create an account'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
      await tester.enterText(find.byType(TextFormField).at(1), '123');
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Use at least 6 characters'), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('forgot password sends a reset link', (tester) async {
      final auth = FakeAuthRepository();
      await pumpApp(tester, auth: auth);
      await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send link'));
      await tester.pumpAndSettle();

      expect(auth.calls, ['reset:a@b.com']);
      expect(find.textContaining('reset link is on its way'), findsOneWidget);
    });
  });

  group('setup', () {
    testWidgets('new Google user picks a role and finishes the profile', (
      tester,
    ) async {
      final auth = FakeAuthRepository()..googleResult = _user;
      final profiles = FakeProfileRepository();
      await pumpApp(tester, auth: auth, profiles: profiles);

      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();
      expect(find.text('How will you use BloodLink?'), findsOneWidget);

      await tester.tap(find.text('I need blood'));
      await tester.pumpAndSettle();
      expect(find.text('Your profile'), findsOneWidget);
      // Requester-only: no donor fields.
      expect(find.text('Blood group'), findsNothing);
      expect(find.text('Available to donate'), findsNothing);
      // Name is pre-filled from the Google account.
      expect(find.widgetWithText(TextFormField, 'Ali'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '0300 1234567',
      );
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();

      expect(profiles.saved.single.phone, '+923001234567');
      expect(profiles.saved.single.email, 'ali@example.com');
      expect(profiles.saved.single.profile.role, UserRole.requester);
      expect(find.text('No open requests'), findsOneWidget);
    });

    testWidgets('donor must choose a blood group', (tester) async {
      final profiles = FakeProfileRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(signedIn: _user),
        profiles: profiles,
      );
      await tester.tap(find.text('I want to donate'));
      await tester.pumpAndSettle();

      expect(
        find.text('Final eligibility is decided by the blood bank.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '03001234567',
      );
      await tester.ensureVisible(find.text('Finish'));
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(find.text('Choose your blood group'), findsOneWidget);
      expect(profiles.saved, isEmpty);

      await tester.ensureVisible(find.text('O-'));
      await tester.tap(find.text('O-'));
      await tester.ensureVisible(find.text('Finish'));
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(profiles.saved.single.profile.bloodGroup, BloodGroup.oNegative);
      // A new donor lands on "For me", which first asks for a location.
      expect(find.text('Set your location'), findsOneWidget);
    });

    testWidgets('an invalid phone number blocks saving', (tester) async {
      final profiles = FakeProfileRepository();
      await pumpApp(
        tester,
        auth: FakeAuthRepository(signedIn: _user),
        profiles: profiles,
      );
      await tester.tap(find.text('I need blood'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '12345',
      );
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Enter a Pakistani mobile'), findsOneWidget);
      expect(profiles.saved, isEmpty);
    });

    testWidgets('rules refusing the save explain why', (tester) async {
      final profiles = FakeProfileRepository()
        ..failure = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        );
      await pumpApp(
        tester,
        auth: FakeAuthRepository(signedIn: _user),
        profiles: profiles,
      );
      await tester.tap(find.text('I need blood'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Mobile number'),
        '03001234567',
      );
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Security rules may not'), findsOneWidget);
      expect(find.text('Your profile'), findsOneWidget);
    });

    testWidgets('user who left mid-setup resumes at the role step', (
      tester,
    ) async {
      await pumpApp(tester, auth: FakeAuthRepository(signedIn: _user));
      expect(find.text('How will you use BloodLink?'), findsOneWidget);
    });
  });

  group('signed in and set up', () {
    late FakeAuthRepository auth;
    late FakeProfileRepository profiles;

    setUp(() {
      auth = FakeAuthRepository(signedIn: _user);
      profiles = FakeProfileRepository({'u1': _profile});
    });

    testWidgets('lands on the Requests tab', (tester) async {
      await pumpApp(tester, auth: auth, profiles: profiles);
      expect(find.widgetWithText(AppBar, 'Requests'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('sign out from the drawer returns to sign-in', (tester) async {
      await pumpApp(tester, auth: auth, profiles: profiles);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('Ali'), findsOneWidget);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('theme can be switched in Settings and is saved', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final settings = FakeLocalSettings(onboardingSeen: true);
      await pumpApp(tester, settings: settings, auth: auth, profiles: profiles);

      expect(_brightness(tester), Brightness.light);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.dark);
      expect(settings.themeMode, ThemeMode.dark);
    });

    testWidgets('unknown route shows not-found instead of crashing', (
      tester,
    ) async {
      final container = await pumpApp(tester, auth: auth, profiles: profiles);
      container.read(routerProvider).go('/does-not-exist');
      await tester.pumpAndSettle();

      expect(find.text('Page not found'), findsOneWidget);
      await tester.tap(find.text('Go to home'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Requests'), findsOneWidget);
    });
  });
}
