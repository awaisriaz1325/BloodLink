import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

import 'dart:async';

void main() {
  testWidgets('share sends the request text and no personal details', (
    tester,
  ) async {
    final sharer = FakeTextSharer();
    final container = await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: const AppUser(uid: 'me')),
      profiles: FakeProfileRepository({
        'me': const UserProfile(
          uid: 'me',
          displayName: 'Ali',
          role: UserRole.donor,
          bloodGroup: BloodGroup.oPositive,
          available: true,
        ),
      }),
      requests: FakeRequestRepository([
        BloodRequest(
          id: 'r1',
          requesterUid: 'bob',
          bloodGroup: BloodGroup.aPositive,
          units: 2,
          hospitalId: 'h',
          hospitalName: 'PIMS',
          urgency: Urgency.high,
          status: RequestStatus.open,
          verified: false,
          createdAt: testNow,
          expiresAt: testNow.add(const Duration(hours: 5)),
        ),
      ]),
      sharer: sharer,
    );
    unawaited(
      container.read(routerProvider).push(AppRoutes.requestDetail('r1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share this request'));
    await tester.pumpAndSettle();

    expect(sharer.shared.single, contains('A+, 2 units at PIMS'));
    expect(sharer.shared.single, isNot(contains('bob')));
  });
}
