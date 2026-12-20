import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/impact/presentation/impact_screen.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');

Future<void> _openImpact(
  WidgetTester tester,
  UserProfile profile, {
  FakeDonationLogStore? log,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    auth: FakeAuthRepository(signedIn: _me),
    profiles: FakeProfileRepository({'me': profile}),
    donationLog: log,
  );
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Impact'),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _badge(String title, String state) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(title)}, $state'));

void main() {
  testWidgets('counts, lives and badges for a donor', (tester) async {
    final semantics = tester.ensureSemantics();
    await _openImpact(
      tester,
      const UserProfile(
        uid: 'me',
        displayName: 'Sara Khan',
        role: UserRole.donor,
        bloodGroup: BloodGroup.oNegative,
        available: true,
        donationCount: 3,
        criticalCount: 1,
      ),
    );

    expect(find.text('3 donations'), findsOneWidget);
    expect(find.text('Up to 9 lives helped'), findsOneWidget);
    for (final earned in ['First donation', 'Regular', 'Critical responder']) {
      expect(_badge(earned, 'Earned'), findsOneWidget, reason: earned);
    }
    for (final locked in ['Hero', 'Champion']) {
      expect(_badge(locked, 'Locked'), findsOneWidget, reason: locked);
    }
    expect(find.text(ImpactScreen.disclaimer), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('one donation reads in the singular', (tester) async {
    await _openImpact(
      tester,
      const UserProfile(
        uid: 'me',
        displayName: 'Sara Khan',
        role: UserRole.both,
        bloodGroup: BloodGroup.aPositive,
        available: true,
        donationCount: 1,
      ),
    );
    expect(find.text('1 donation'), findsOneWidget);
    expect(find.text('Up to 3 lives helped'), findsOneWidget);
  });

  testWidgets('requesters are told Impact is for donors', (tester) async {
    await _openImpact(
      tester,
      const UserProfile(
        uid: 'me',
        displayName: 'Ali Raza',
        role: UserRole.requester,
        available: false,
      ),
    );
    expect(find.text('Impact is for donors'), findsOneWidget);
  });

  testWidgets('donation history from this phone, as a table', (tester) async {
    final log = FakeDonationLogStore();
    await log.record(
      DonationEntry(
        requestId: 'r1',
        hospital: 'PIMS',
        donatedAt: DateTime(2026, 12, 1),
        critical: true,
      ),
    );
    await _openImpact(
      tester,
      const UserProfile(
        uid: 'me',
        displayName: 'Sara Khan',
        role: UserRole.donor,
        bloodGroup: BloodGroup.oNegative,
        available: true,
        donationCount: 1,
      ),
      log: log,
    );
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('1 Dec 2026'), findsOneWidget);
    expect(find.text('PIMS'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('Recorded on this phone'), findsOneWidget);
  });

  testWidgets('no history yet says so', (tester) async {
    await _openImpact(
      tester,
      const UserProfile(
        uid: 'me',
        displayName: 'Sara Khan',
        role: UserRole.donor,
        bloodGroup: BloodGroup.oNegative,
        available: true,
      ),
    );
    expect(
      find.text('No donations recorded on this phone yet.'),
      findsOneWidget,
    );
  });
}
