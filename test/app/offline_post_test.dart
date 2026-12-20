import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');

Future<void> _fillAndPost(WidgetTester tester) async {
  await tester.tap(find.text('New request'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('A+'));
  await tester.tap(find.text('Choose hospital'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Holy Family Hospital').last);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Post request'));
  await tester.tap(find.text('Post request'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('offline post waits on the phone, then sends when online', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final connectivity = FakeConnectivityService(online: false);
    final requests = FakeRequestRepository();
    final pending = FakePendingRequestStore();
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
      requests: requests,
      connectivity: connectivity,
      pendingRequests: pending,
    );

    await _fillAndPost(tester);

    expect(requests.requests, isEmpty);
    expect(
      find.text(
        "Saved on this phone. It will be sent when you're back online.",
      ),
      findsOneWidget,
    );
    expect(
      find.text('Waiting to send · A+ at Holy Family Hospital'),
      findsOneWidget,
    );

    connectivity.setOnline(true);
    await tester.pumpAndSettle();
    // The "sent" message queues behind the "saved" one.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(
      requests.requests.values.single.hospitalName,
      'Holy Family Hospital',
    );
    expect(find.textContaining('Waiting to send'), findsNothing);
    expect(
      find.text('Your request for Holy Family Hospital was sent.'),
      findsOneWidget,
    );
  });

  testWidgets('a waiting request can be deleted', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pending = FakePendingRequestStore();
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
      connectivity: FakeConnectivityService(online: false),
      pendingRequests: pending,
    );
    await _fillAndPost(tester);
    await tester.tap(find.byTooltip('Delete waiting request'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Waiting to send'), findsNothing);
    expect(await pending.all(), isEmpty);
  });
}
