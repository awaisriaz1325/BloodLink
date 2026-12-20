import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/presentation/requester_offers_section.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');
const _pims = GeoCoord(33.70227, 73.05253);

BloodRequest _myRequest({int units = 2, String requester = 'me'}) =>
    BloodRequest(
      id: 'pims',
      requesterUid: requester,
      bloodGroup: BloodGroup.aPositive,
      units: units,
      hospitalId: 'islamabad-pims',
      hospitalName: 'PIMS',
      urgency: Urgency.high,
      status: RequestStatus.open,
      verified: false,
      createdAt: testNow.subtract(const Duration(hours: 1)),
      expiresAt: testNow.add(const Duration(hours: 5)),
      location: _pims,
    );

DonorResponse _offer(
  String uid,
  String name, {
  ResponseStatus status = ResponseStatus.offered,
  DistanceBand? liveBand,
  int? eta,
}) => DonorResponse(
  requestId: 'pims',
  donorUid: uid,
  donorName: name,
  bloodGroup: BloodGroup.oNegative,
  offerBand: DistanceBand.from5to10,
  status: status,
  liveBand: liveBand,
  etaMinutes: eta,
  updatedAt: testNow,
);

class _World {
  _World({int units = 2, List<DonorResponse>? offers})
    : requests = FakeRequestRepository([_myRequest(units: units)]),
      responses = FakeResponseRepository(offers ?? [_offer('d1', 'Sara')]) {
    requests.locks['me'] = 'pims';
    responses.contacts[('pims', 'd1', 'd1')] = const ContactCard(
      name: 'Sara Khan',
      phone: '+923001112222',
    );
  }

  final FakeRequestRepository requests;
  final FakeResponseRepository responses;
}

const _requester = UserProfile(
  uid: 'me',
  displayName: 'Ali Raza',
  role: UserRole.requester,
  available: false,
);

Future<_World> _open(WidgetTester tester, [_World? given]) async {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final world = given ?? _World();
  await pumpApp(
    tester,
    auth: FakeAuthRepository(signedIn: _me),
    profiles: FakeProfileRepository({'me': _requester}),
    requests: world.requests,
    responses: world.responses,
  );
  await _tab(tester, 'Requests');
  await tester.tap(find.text('PIMS'));
  await tester.pumpAndSettle();
  return world;
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

Finder _inOffer(String name, Finder finder) => find.descendant(
  of: find.ancestor(
    of: find.textContaining(name),
    matching: find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('offer-'),
    ),
  ),
  matching: finder,
);

List<CircleMarker> _rings(WidgetTester tester) => [
  for (final layer in tester.widgetList<CircleLayer>(find.byType(CircleLayer)))
    ...layer.circles,
];

void main() {
  testWidgets('offers are listed with name, group and band', (tester) async {
    await _open(tester);
    expect(find.text('Offers'), findsOneWidget);
    expect(find.text('Sara · O- · 5–10 km'), findsOneWidget);
    expect(find.text('None covered yet'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
  });

  testWidgets('confirm shares my number and reveals the donor', (tester) async {
    final world = await _open(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(world.responses.calls, ['confirm d1 Ali +923001234567']);
    expect(find.text('1 of 2 units covered'), findsOneWidget);
    expect(find.text('+923001112222'), findsOneWidget);
    expect(find.text('Call'), findsOneWidget);
  });

  testWidgets('decline leaves a quiet Declined row', (tester) async {
    final world = await _open(tester);
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();

    expect(world.responses.calls, ['decline d1']);
    expect(_inOffer('Sara', find.text('Declined')), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
  });

  testWidgets('live trip status, then arrival and donation done', (
    tester,
  ) async {
    final world = await _open(
      tester,
      _World(
        offers: [
          _offer(
            'd1',
            'Sara',
            status: ResponseStatus.enRoute,
            liveBand: DistanceBand.from2to5,
            eta: 8,
          ),
        ],
      ),
    );
    expect(find.text('~2–5 km away · about 8 min'), findsOneWidget);

    world.responses.put(_offer('d1', 'Sara', status: ResponseStatus.arrived));
    await tester.pumpAndSettle();
    expect(_inOffer('Sara', find.text('Arrived')), findsOneWidget);

    await tester.tap(find.text('Donation done'));
    await tester.pumpAndSettle();
    expect(world.responses.calls.last, 'status d1 donated');
  });

  testWidgets('cancel a confirmed donor after asking', (tester) async {
    final world = await _open(
      tester,
      _World(offers: [_offer('d1', 'Sara', status: ResponseStatus.confirmed)]),
    );
    await tester.tap(find.text('Cancel donor'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel donor'));
    await tester.pumpAndSettle();
    expect(world.responses.calls.last, 'cancel d1 requester');
  });

  testWidgets('all units covered, yet a third offer can still be confirmed', (
    tester,
  ) async {
    await _open(
      tester,
      _World(
        units: 1,
        offers: [
          _offer('d1', 'Sara', status: ResponseStatus.confirmed),
          _offer('d2', 'Bilal', status: ResponseStatus.enRoute),
          _offer('d3', 'Hina'),
        ],
      ),
    );
    expect(find.text('All units covered'), findsOneWidget);
    expect(_inOffer('Hina', find.text('Confirm')), findsOneWidget);
  });

  test('units line wording', () {
    expect(unitsCoveredLabel(0, 3), 'None covered yet');
    expect(unitsCoveredLabel(1, 3), '1 of 3 units covered');
    expect(unitsCoveredLabel(3, 3), 'All units covered');
    expect(unitsCoveredLabel(4, 3), 'All units covered');
  });

  testWidgets('requester radar rings an en-route donor around the hospital', (
    tester,
  ) async {
    await _open(
      tester,
      _World(
        offers: [
          _offer(
            'd1',
            'Sara',
            status: ResponseStatus.enRoute,
            liveBand: DistanceBand.from2to5,
            eta: 8,
          ),
        ],
      ),
    );
    await _tab(tester, 'Radar');

    final rings = _rings(tester);
    expect(rings.map((c) => c.key), [const Key('ring-d1')]);
    expect(rings.single.point, const LatLng(33.70227, 73.05253));
    expect(rings.single.radius, 5000);
    expect(rings.single.useRadiusInMeter, isTrue);
    expect(find.byKey(const Key('my-request')), findsOneWidget);
  });

  testWidgets('a donor on a trip sees the destination on the radar', (
    tester,
  ) async {
    final responses = FakeResponseRepository([
      _offer('me', 'Sara', status: ResponseStatus.confirmed),
    ]);
    await pumpApp(
      tester,
      auth: FakeAuthRepository(signedIn: _me),
      profiles: FakeProfileRepository({
        'me': const UserProfile(
          uid: 'me',
          displayName: 'Sara Khan',
          role: UserRole.donor,
          bloodGroup: BloodGroup.oNegative,
          available: true,
        ),
      }),
      requests: FakeRequestRepository([_myRequest(requester: 'req1')]),
      responses: responses,
      settings: FakeLocalSettings(onboardingSeen: true)
        ..offeredRequestIds.add('pims'),
    );
    await _tab(tester, 'Radar');
    expect(find.byKey(const Key('trip-destination')), findsOneWidget);
    expect(_rings(tester), isEmpty);
  });
}
