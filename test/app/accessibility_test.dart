import 'dart:async';

import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');
const _admin = UserProfile(
  uid: 'me',
  displayName: 'Ali',
  role: UserRole.both,
  bloodGroup: BloodGroup.oPositive,
  available: true,
  isAdmin: true,
);

final _request = BloodRequest(
  id: 'r1',
  requesterUid: 'bob',
  bloodGroup: BloodGroup.aPositive,
  units: 2,
  hospitalId: 'h',
  hospitalName: 'Holy Family Hospital',
  urgency: Urgency.critical,
  status: RequestStatus.open,
  verified: true,
  createdAt: testNow,
  expiresAt: testNow.add(const Duration(hours: 5)),
);

/// A phone-wide, very tall window, so whole screens are built and checked,
/// not just what fits above the fold.
void _tallWindow(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Flutter's built-in checks: 48x48 tap targets, labelled controls and
/// WCAG AA text contrast, in light and dark themes.
Future<void> _meetsGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

void main() {
  final screens = <String, String>{
    'requests feed': AppRoutes.requests,
    'request detail': AppRoutes.requestDetail('r1'),
    'donate': AppRoutes.donate,
    'impact': AppRoutes.impact,
    'admin': AppRoutes.admin,
    'hospitals': AppRoutes.hospitals,
    'settings': AppRoutes.settings,
    'edit profile': AppRoutes.editProfile,
    'new request': AppRoutes.newRequest,
  };

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final MapEntry(key: name, value: path) in screens.entries) {
      testWidgets('$name meets accessibility guidelines (${mode.name})', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        _tallWindow(tester);
        final container = await pumpApp(
          tester,
          settings: FakeLocalSettings(onboardingSeen: true, themeMode: mode),
          auth: FakeAuthRepository(signedIn: _me),
          profiles: FakeProfileRepository({'me': _admin}),
          requests: FakeRequestRepository([_request]),
        );
        if (path.startsWith(AppRoutes.requests) && path != AppRoutes.requests ||
            !{
              AppRoutes.donate,
              AppRoutes.impact,
              AppRoutes.requests,
            }.contains(path)) {
          unawaited(container.read(routerProvider).push(path));
        } else {
          container.read(routerProvider).go(path);
        }
        await tester.pumpAndSettle();
        await _meetsGuidelines(tester);
        semantics.dispose();
      });
    }
  }

  testWidgets('sign-in meets accessibility guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    _tallWindow(tester);
    await pumpApp(tester);
    await _meetsGuidelines(tester);
    semantics.dispose();
  });
}
