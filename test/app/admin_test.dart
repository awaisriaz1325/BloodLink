import 'dart:async';

import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/features/admin/domain/report.dart';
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

UserProfile _profile({bool admin = false}) => UserProfile(
  uid: 'me',
  displayName: 'Ali',
  role: UserRole.both,
  bloodGroup: BloodGroup.oPositive,
  available: true,
  isAdmin: admin,
);

BloodRequest _request(
  String id, {
  String owner = 'bob',
  Urgency urgency = Urgency.high,
  String hospital = 'Holy Family Hospital',
  bool flagged = false,
  bool verified = false,
}) => BloodRequest(
  id: id,
  requesterUid: owner,
  bloodGroup: BloodGroup.aPositive,
  units: 2,
  hospitalId: 'h-$id',
  hospitalName: hospital,
  urgency: urgency,
  status: RequestStatus.open,
  verified: verified,
  flagged: flagged,
  createdAt: testNow.subtract(const Duration(hours: 1)),
  expiresAt: testNow.add(const Duration(hours: 5)),
);

Future<void> _openDrawer(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Open navigation menu').first);
  await tester.pumpAndSettle();
}

Future<void> _openAdmin(WidgetTester tester) async {
  await _openDrawer(tester);
  await tester.tap(find.text('Admin'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the Admin entry shows only for admins', (tester) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile()}),
    );
    await _openDrawer(tester);
    expect(find.text('Admin'), findsNothing);
    expect(find.text('Edit profile'), findsOneWidget);
  });

  testWidgets('a non-admin who types /admin is sent home', (tester) async {
    final container = await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile()}),
    );
    container.read(routerProvider).go(AppRoutes.admin);
    await tester.pumpAndSettle();
    expect(find.text('Moderation'), findsNothing);
  });

  testWidgets('admin table lists requests and filters flagged ones', (
    tester,
  ) async {
    final requests = FakeRequestRepository([
      _request('r1', hospital: 'PIMS'),
      _request('r2', hospital: 'Holy Family Hospital', flagged: true),
    ]);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile(admin: true)}),
      requests: requests,
    );
    await _openAdmin(tester);

    expect(find.text('Moderation'), findsOneWidget);
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('PIMS'), findsOneWidget);
    expect(find.text('Holy Family Hospital'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Flagged'));
    await tester.pumpAndSettle();
    expect(find.text('PIMS'), findsNothing);
    expect(find.text('Holy Family Hospital'), findsOneWidget);
  });

  testWidgets('admin can verify, flag and fulfil from a row', (tester) async {
    final requests = FakeRequestRepository([_request('r1', hospital: 'PIMS')]);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile(admin: true)}),
      requests: requests,
    );
    await _openAdmin(tester);

    await tester.tap(find.text('PIMS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark verified'));
    await tester.pumpAndSettle();
    expect(requests.requests['r1']!.verified, isTrue);

    await tester.tap(find.text('PIMS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flag and hide'));
    await tester.pumpAndSettle();
    expect(requests.requests['r1']!.flagged, isTrue);

    await tester.tap(find.text('PIMS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark fulfilled'));
    await tester.pumpAndSettle();
    expect(requests.requests['r1']!.status, RequestStatus.fulfilled);
  });

  testWidgets('the table sorts by hospital when its header is tapped', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile(admin: true)}),
      requests: FakeRequestRepository([
        _request('r1', hospital: 'Zainab Hospital'),
        _request('r2', hospital: 'Aga Hospital'),
      ]),
    );
    await _openAdmin(tester);
    await tester.tap(find.text('Hospital'));
    await tester.pumpAndSettle();
    final a = tester.getTopLeft(find.text('Aga Hospital')).dy;
    final z = tester.getTopLeft(find.text('Zainab Hospital')).dy;
    expect(a, lessThan(z));
    await tester.tap(find.text('Hospital'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Aga Hospital')).dy,
      greaterThan(tester.getTopLeft(find.text('Zainab Hospital')).dy),
    );
  });

  testWidgets('reports tab lists open reports and resolves them', (
    tester,
  ) async {
    final requests = FakeRequestRepository([_request('r1', hospital: 'PIMS')]);
    final admin = FakeAdminRepository(requests, [
      RequestReport(
        id: 'r1_carol',
        requestId: 'r1',
        reporterUid: 'carol',
        reason: ReportReason.fake,
        createdAt: testNow,
      ),
    ]);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile(admin: true)}),
      requests: requests,
      admin: admin,
    );
    await _openAdmin(tester);
    await tester.tap(find.text('Reports (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Looks fake or spam'), findsOneWidget);
    expect(find.textContaining('PIMS'), findsOneWidget);

    await tester.tap(find.text('Resolve'));
    await tester.pumpAndSettle();
    expect(admin.resolved, ['r1_carol']);
    expect(find.text('No open reports'), findsOneWidget);
  });

  testWidgets('anyone can report someone else\'s request once', (tester) async {
    final requests = FakeRequestRepository([_request('r1')]);
    final admin = FakeAdminRepository(requests);
    final container = await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile()}),
      requests: requests,
      admin: admin,
    );
    unawaited(
      container.read(routerProvider).push(AppRoutes.requestDetail('r1')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Report this request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asks for money or private contact'));
    await tester.pumpAndSettle();
    expect(admin.reports.keys, ['r1_me']);
    expect(admin.reports['r1_me']!.reason, ReportReason.contactInPost);
    expect(find.textContaining('An admin will review it'), findsOneWidget);
  });

  testWidgets('you cannot report your own request', (tester) async {
    final container = await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile()}),
      requests: FakeRequestRepository([_request('r1', owner: 'me')]),
    );
    unawaited(
      container.read(routerProvider).push(AppRoutes.requestDetail('r1')),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Report this request'), findsNothing);
  });

  testWidgets('a failed report says so', (tester) async {
    final requests = FakeRequestRepository([_request('r1')]);
    final admin = FakeAdminRepository(requests)..reportError = StateError('x');
    final container = await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile()}),
      requests: requests,
      admin: admin,
    );
    unawaited(
      container.read(routerProvider).push(AppRoutes.requestDetail('r1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Report this request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Something else'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not send the report'), findsOneWidget);
  });
}
