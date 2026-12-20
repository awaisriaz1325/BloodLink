import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');

void main() {
  testWidgets('edit profile is prefilled and saves without losing counts', (
    tester,
  ) async {
    final profiles = FakeProfileRepository(
      {
        'me': UserProfile(
          uid: 'me',
          displayName: 'Ali',
          role: UserRole.donor,
          bloodGroup: BloodGroup.oPositive,
          available: true,
          lastDonationAt: DateTime(2026, 6, 1),
          donationCount: 3,
          criticalCount: 1,
          isAdmin: true,
        ),
      },
      {'me': '+923001234567'},
    );
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: profiles,
    );

    await tester.tap(find.byTooltip('Open navigation menu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Edit profile'), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == '0300 1234567',
      ),
      findsOneWidget,
    );
    expect(find.text('Scan donor card'), findsOneWidget);

    await tester.enterText(find.text('Ali'), 'Ali Khan');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    final saved = profiles.saved.single;
    expect(saved.profile.displayName, 'Ali Khan');
    expect(saved.profile.role, UserRole.donor);
    expect(saved.profile.bloodGroup, BloodGroup.oPositive);
    expect(saved.profile.donationCount, 3);
    expect(saved.profile.isAdmin, isTrue);
    expect(saved.phone, '+923001234567');
    expect(find.text('Profile saved.'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Edit profile'), findsNothing);
  });
}
