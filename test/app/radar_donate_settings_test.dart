import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/location/presentation/location_sheet.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');

UserProfile _donor({DateTime? lastDonationAt}) => UserProfile(
  uid: 'me',
  displayName: 'Sara',
  role: UserRole.donor,
  bloodGroup: BloodGroup.oNegative,
  available: true,
  lastDonationAt: lastDonationAt,
);

final _pimsRequest = BloodRequest(
  id: 'pims',
  requesterUid: 'other',
  bloodGroup: BloodGroup.aPositive,
  units: 2,
  hospitalId: 'islamabad-pakistan-institute-of-medical-sciences-pims',
  hospitalName: 'PIMS',
  urgency: Urgency.high,
  status: RequestStatus.open,
  verified: false,
  createdAt: testNow.subtract(const Duration(hours: 1)),
  expiresAt: testNow.add(const Duration(hours: 5)),
  location: const GeoCoord(33.70227, 73.05253),
);

Future<FakeLocalSettings> _pump(
  WidgetTester tester, {
  UserProfile? profile,
  String? area = 'rawalpindi-holy-family-hospital',
}) async {
  // A tall window so the whole twin-city map fits.
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final settings = FakeLocalSettings(
    onboardingSeen: true,
    areaHospitalId: area,
  );
  await pumpApp(
    tester,
    auth: FakeAuthRepository(signedIn: _me),
    profiles: FakeProfileRepository({'me': profile ?? _donor()}),
    requests: FakeRequestRepository([_pimsRequest]),
    settings: settings,
  );
  return settings;
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Radar', () {
    testWidgets('map with hospitals, my match and my position', (tester) async {
      await _pump(tester);
      await _tab(tester, 'Radar');

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('hospital-'),
        ),
        findsNWidgets(21),
      );
      expect(find.byKey(const Key('match-pims')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('match-pims')),
          matching: find.text('A+'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('my-location')), findsOneWidget);
      expect(find.text('1 match within 10 km'), findsOneWidget);
      expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);

      await tester.tap(find.byKey(const Key('match-pims')));
      await tester.pumpAndSettle();
      expect(find.text('2 units of A+'), findsOneWidget);
    });

    testWidgets('without a location: no position, and a way to set one', (
      tester,
    ) async {
      await _pump(tester, area: null);
      await _tab(tester, 'Radar');

      expect(find.byKey(const Key('my-location')), findsNothing);
      expect(find.byKey(const Key('match-pims')), findsNothing);
      await tester.tap(find.text('Set location'));
      await tester.pumpAndSettle();
      expect(find.text(LocationSheet.rationale), findsOneWidget);
    });
  });

  group('Donate', () {
    testWidgets('never donated: can donate now', (tester) async {
      await _pump(tester);
      await _tab(tester, 'Donate');
      expect(find.text('You can donate now'), findsOneWidget);
      expect(
        find.text('Final eligibility is decided by the blood bank.'),
        findsOneWidget,
      );
    });

    testWidgets('donated 30 days ago: countdown with the date', (tester) async {
      await _pump(
        tester,
        profile: _donor(
          lastDonationAt: testNow.subtract(const Duration(days: 30)),
        ),
      );
      await _tab(tester, 'Donate');
      expect(find.text('Eligible again in 54 days'), findsOneWidget);
      expect(find.text('On 12 Feb 2027'), findsOneWidget);
    });
  });

  group('Settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Open navigation menu').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
    }

    testWidgets('match radius persists', (tester) async {
      final settings = await _pump(tester);
      await openSettings(tester);
      await tester.tap(find.text('20 km'));
      await tester.pumpAndSettle();
      expect(settings.matchRadiusKm, 20);
    });

    testWidgets('my area can be picked and cleared', (tester) async {
      final settings = await _pump(tester, area: null);
      await openSettings(tester);
      expect(find.text('Not set'), findsOneWidget);

      await tester.tap(find.text('My area'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'cda');
      await tester.pumpAndSettle();
      await tester.tap(find.text('CDA Hospital'));
      await tester.pumpAndSettle();
      expect(find.text('CDA Hospital'), findsOneWidget);
      expect(settings.areaHospitalId, 'islamabad-cda-hospital');

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('Not set'), findsOneWidget);
      expect(settings.areaHospitalId, isNull);
    });

    testWidgets('an area that is no longer listed says so', (tester) async {
      await _pump(tester, area: 'gone-hospital');
      await openSettings(tester);
      expect(find.text('No longer listed. Pick again.'), findsOneWidget);
    });
  });
}
