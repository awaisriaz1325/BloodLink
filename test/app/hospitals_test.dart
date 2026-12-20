import 'dart:async';
import 'dart:convert';

import 'package:bloodlink/app/router.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/hospitals/data/overpass_hospital_api.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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

OverpassHospitalApi _api(Future<http.Response> Function() respond) =>
    OverpassHospitalApi(MockClient((_) => respond()));

http.Response _one() => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'elements': [
        {
          'type': 'node',
          'id': 77,
          'lat': 33.6408,
          'lon': 73.0571,
          'tags': {'name': 'Fresh From OSM Hospital'},
        },
      ],
    }),
  ),
  200,
);

void main() {
  testWidgets('first visit fetches the live list and adds new places', (
    tester,
  ) async {
    var calls = 0;
    final container = await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile}),
      hospitalApi: _api(() async {
        calls++;
        return _one();
      }),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.hospitals));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(
      find.textContaining('Updated from OpenStreetMap on 20 Dec 2026'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Fresh From OSM Hospital'), 300);
    expect(find.text('Fresh From OSM Hospital'), findsOneWidget);
  });

  testWidgets('a failed update keeps the built-in list and says so', (
    tester,
  ) async {
    final container = await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({'me': _profile}),
      hospitalApi: _api(() async => http.Response('busy', 429)),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.hospitals));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not update the list. Showing the saved one.'),
      findsOneWidget,
    );
    expect(find.textContaining('built into the app'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Holy Family Hospital'), 300);
    expect(find.text('Holy Family Hospital'), findsOneWidget);
  });
}
