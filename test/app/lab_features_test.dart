import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me');
const _profile = UserProfile(
  uid: 'me',
  displayName: 'Ali',
  role: UserRole.donor,
  bloodGroup: BloodGroup.oPositive,
  available: true,
);

void main() {
  testWidgets('help answers can be selected and copied', (tester) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile}),
    );
    await tester.tap(find.byTooltip('Open navigation menu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How do requests work?'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is SelectableText && (w.data ?? '').contains('one open request'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('help links to the official FAQ page', (tester) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile}),
    );
    await tester.tap(find.byTooltip('Open navigation menu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();
    expect(
      find.text('Official FAQ (Punjab Blood Transfusion Authority)'),
      findsOneWidget,
    );
  });

  testWidgets('impact badges are laid out in a grid', (tester) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile}),
    );
    await tester.tap(find.byIcon(Icons.emoji_events_outlined).last);
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsOneWidget);
  });
}
