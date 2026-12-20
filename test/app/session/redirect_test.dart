import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/app/session/session_status.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const user = AppUser(uid: 'u1');
  const ready = SessionReady(
    user,
    UserProfile(uid: 'u1', displayName: 'Ali', role: UserRole.donor),
  );

  const admin = SessionReady(
    user,
    UserProfile(
      uid: 'u1',
      displayName: 'Ali',
      role: UserRole.donor,
      isAdmin: true,
    ),
  );

  final cases = <(String, SessionStatus, String, String?)>[
    (
      'loading holds on splash',
      const SessionLoading(),
      AppRoutes.home,
      AppRoutes.splash,
    ),
    ('loading stays on splash', const SessionLoading(), AppRoutes.splash, null),
    (
      'error shows splash',
      const SessionError('x'),
      AppRoutes.home,
      AppRoutes.splash,
    ),
    (
      'first launch goes to intro',
      const NeedsOnboarding(),
      AppRoutes.splash,
      AppRoutes.intro,
    ),
    ('intro stays on intro', const NeedsOnboarding(), AppRoutes.intro, null),
    (
      'signed out goes to sign-in',
      const SignedOut(),
      AppRoutes.home,
      AppRoutes.signIn,
    ),
    (
      'signed out cannot reach setup',
      const SignedOut(),
      AppRoutes.setupRole,
      AppRoutes.signIn,
    ),
    ('sign-in stays', const SignedOut(), AppRoutes.signIn, null),
    (
      'new user goes to role choice',
      const NeedsSetup(user),
      AppRoutes.signIn,
      AppRoutes.setupRole,
    ),
    (
      'reopened mid-setup resumes setup',
      const NeedsSetup(user),
      AppRoutes.splash,
      AppRoutes.setupRole,
    ),
    (
      'setup cannot skip to home',
      const NeedsSetup(user),
      AppRoutes.home,
      AppRoutes.setupRole,
    ),
    (
      'profile step is allowed in setup',
      const NeedsSetup(user),
      AppRoutes.setupProfile,
      null,
    ),
    ('ready leaves splash for home', ready, AppRoutes.splash, AppRoutes.home),
    ('ready leaves sign-in for home', ready, AppRoutes.signIn, AppRoutes.home),
    (
      'ready leaves setup for home',
      ready,
      AppRoutes.setupProfile,
      AppRoutes.home,
    ),
    ('ready stays home', ready, AppRoutes.home, null),
    ('ready root goes home', ready, AppRoutes.root, AppRoutes.home),
    ('ready may open a request', ready, AppRoutes.requestDetail('r1'), null),
    ('ready may open settings', ready, AppRoutes.settings, null),
    (
      'signed out cannot open a request',
      const SignedOut(),
      AppRoutes.requestDetail('r1'),
      AppRoutes.signIn,
    ),
    ('ready lets unknown paths reach not-found', ready, '/nope', null),
    ('a non-admin cannot open admin', ready, AppRoutes.admin, AppRoutes.home),
    ('an admin may open admin', admin, AppRoutes.admin, null),
    ('anyone ready may edit their profile', ready, AppRoutes.editProfile, null),
  ];

  for (final (name, status, location, expected) in cases) {
    test(name, () => expect(redirectFor(status, location), expected));
  }
}
