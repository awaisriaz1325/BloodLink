import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');
const _banner = 'Started by a shake. Check the details, then post.';

Future<FakeShakeService> _pump(
  WidgetTester tester, {
  required bool enabled,
  FakeLocalSettings? settings,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final shakes = FakeShakeService();
  await pumpApp(
    tester,
    auth: FakeAuthRepository(signedIn: _me),
    profiles: FakeProfileRepository({
      'me': const UserProfile(
        uid: 'me',
        displayName: 'Ali Raza',
        role: UserRole.requester,
        available: false,
      ),
    }),
    settings:
        settings ??
        FakeLocalSettings(
          onboardingSeen: true,
          shakeToRequest: enabled,
          areaHospitalId: 'rawalpindi-holy-family-hospital',
        ),
    shakes: shakes,
  );
  return shakes;
}

void main() {
  testWidgets('a shake opens a pre-filled urgent form, posting nothing', (
    tester,
  ) async {
    final shakes = await _pump(tester, enabled: true);
    shakes.shake();
    await tester.pumpAndSettle();

    expect(find.text(_banner), findsOneWidget);
    expect(find.text('New request'), findsWidgets);
    final urgency = tester.widget<SegmentedButton<Urgency>>(
      find.byType(SegmentedButton<Urgency>),
    );
    expect(urgency.selected, {Urgency.critical});
    expect(find.text('Holy Family Hospital'), findsOneWidget);

    shakes.shake(); // already on the form: stays put, one form only
    await tester.pumpAndSettle();
    expect(find.text(_banner), findsOneWidget);
  });

  testWidgets('off by default: a shake does nothing', (tester) async {
    final shakes = await _pump(tester, enabled: false);
    shakes.shake();
    await tester.pumpAndSettle();
    expect(find.text(_banner), findsNothing);
    expect(shakes.listening, isFalse);
  });

  testWidgets('the Settings switch turns it on', (tester) async {
    final settings = FakeLocalSettings(onboardingSeen: true);
    final shakes = await _pump(tester, enabled: false, settings: settings);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shake to request'));
    await tester.pumpAndSettle();
    expect(settings.shakeToRequest, isTrue);
    expect(shakes.listening, isTrue);
  });
}
