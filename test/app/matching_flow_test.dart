import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/location/presentation/location_sheet.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');
const _holyFamilyId = 'rawalpindi-holy-family-hospital';
const _pims = GeoCoord(33.70227, 73.05253);
const _cda = GeoCoord(33.71661, 73.07999);
const _farNorth = GeoCoord(33.9105, 73.05698);

UserProfile _donor({
  UserRole role = UserRole.donor,
  BloodGroup? group = BloodGroup.oNegative,
  bool available = true,
  DateTime? lastDonationAt,
}) => UserProfile(
  uid: 'me',
  displayName: 'Sara',
  role: role,
  bloodGroup: group,
  available: available,
  lastDonationAt: lastDonationAt,
);

BloodRequest _request(
  String id, {
  required String hospital,
  GeoCoord? at,
  BloodGroup group = BloodGroup.aPositive,
}) => BloodRequest(
  id: id,
  requesterUid: 'someone-$id',
  bloodGroup: group,
  units: 2,
  hospitalId: 'h-$id',
  hospitalName: hospital,
  urgency: Urgency.high,
  status: RequestStatus.open,
  verified: false,
  createdAt: testNow.subtract(const Duration(hours: 1)),
  expiresAt: testNow.add(const Duration(hours: 5)),
  location: at,
);

FakeRequestRepository _requests() => FakeRequestRepository([
  _request('pims', hospital: 'PIMS', at: _pims),
  _request('far', hospital: 'Far Hospital', at: _farNorth),
  _request('old', hospital: 'Old Hospital'),
]);

Future<void> _pump(
  WidgetTester tester, {
  UserProfile? profile,
  FakeRequestRepository? requests,
  String? area = _holyFamilyId,
}) => pumpApp(
  tester,
  auth: FakeAuthRepository(signedIn: _me),
  profiles: FakeProfileRepository({'me': profile ?? _donor()}),
  requests: requests ?? _requests(),
  settings: FakeLocalSettings(onboardingSeen: true, areaHospitalId: area),
);

void main() {
  group('For me', () {
    testWidgets('lists nearby compatible requests with a distance band', (
      tester,
    ) async {
      await _pump(tester);

      final forMe = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'For me'),
      );
      expect(forMe.selected, isTrue);
      expect(find.text('PIMS'), findsOneWidget);
      expect(find.text('~5–10 km away'), findsOneWidget);
      expect(find.text('Far Hospital'), findsNothing);
      expect(find.text('Old Hospital'), findsNothing);
    });

    testWidgets('All shows everything, with bands only where known', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();

      expect(find.text('PIMS'), findsOneWidget);
      expect(find.text('Far Hospital'), findsOneWidget);
      expect(find.text('Old Hospital'), findsOneWidget);
      expect(find.text('~5–10 km away'), findsOneWidget);
      expect(find.text('Over 20 km'), findsNothing);
      expect(find.textContaining('km away'), findsNWidgets(2));
    });

    testWidgets('requesters see no chips, just all requests', (tester) async {
      await _pump(tester, profile: _donor(role: UserRole.requester));
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('PIMS'), findsOneWidget);
      expect(find.text('Old Hospital'), findsOneWidget);
    });

    testWidgets('detail shows the band, never the distance', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('PIMS'));
      await tester.pumpAndSettle();
      expect(find.text('About 5–10 km from you'), findsOneWidget);
      expect(find.textContaining('6.8'), findsNothing);
    });
  });

  group('empty states say why', () {
    testWidgets('no location offers to set one', (tester) async {
      await _pump(tester, area: null);
      expect(find.text('Set your location'), findsOneWidget);
      await tester.tap(find.text('Set location'));
      await tester.pumpAndSettle();
      expect(find.text(LocationSheet.rationale), findsOneWidget);
    });

    testWidgets('unavailable', (tester) async {
      await _pump(tester, profile: _donor(available: false));
      expect(find.text("You're marked unavailable"), findsOneWidget);
    });

    testWidgets('not eligible yet, with the date', (tester) async {
      await _pump(
        tester,
        profile: _donor(
          lastDonationAt: testNow.subtract(const Duration(days: 30)),
        ),
      );
      expect(find.text('Eligible again on 12 Feb 2027'), findsOneWidget);
      expect(
        find.text('Final eligibility is decided by the blood bank.'),
        findsOneWidget,
      );
    });

    testWidgets('no blood group', (tester) async {
      await _pump(tester, profile: _donor(group: null));
      expect(find.text('Add your blood group'), findsOneWidget);
    });

    testWidgets('nothing nearby', (tester) async {
      await _pump(tester, requests: FakeRequestRepository());
      expect(find.text('No matching requests nearby'), findsOneWidget);
      expect(
        find.textContaining('within 10 km of Holy Family'),
        findsOneWidget,
      );
    });
  });

  group('alerts', () {
    testWidgets('tab badge counts matches; a new one raises an alert', (
      tester,
    ) async {
      final requests = _requests();
      await _pump(tester, requests: requests);

      final badgeLabel = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('1'),
      );
      expect(badgeLabel, findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      await requests.create(
        NewRequest(
          requesterUid: 'newcomer',
          bloodGroup: BloodGroup.bPositive,
          units: 1,
          hospitalId: 'islamabad-cda-hospital',
          hospitalName: 'CDA Hospital',
          urgency: Urgency.critical,
          expiresAt: testNow.add(const Duration(hours: 6)),
          location: _cda,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('New B+ request'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(find.text('1 unit of B+'), findsOneWidget);
    });

    testWidgets('no alert for matches already there at start', (tester) async {
      await _pump(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
