import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/responses/domain/donor_response.dart';
import 'package:bloodlink/features/responses/presentation/contact_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');
const _holyFamilyId = 'rawalpindi-holy-family-hospital';
const _pims = GeoCoord(33.70227, 73.05253);
const _consentNote =
    'Your number is shared only if the requester confirms you.';

const _donor = UserProfile(
  uid: 'me',
  displayName: 'Sara Khan',
  role: UserRole.donor,
  bloodGroup: BloodGroup.oNegative,
  available: true,
);

BloodRequest _pimsRequest({RequestStatus status = RequestStatus.open}) =>
    BloodRequest(
      id: 'pims',
      requesterUid: 'req1',
      bloodGroup: BloodGroup.aPositive,
      units: 2,
      hospitalId: 'islamabad-pims',
      hospitalName: 'PIMS',
      urgency: Urgency.high,
      status: status,
      verified: false,
      createdAt: testNow.subtract(const Duration(hours: 1)),
      expiresAt: testNow.add(const Duration(hours: 5)),
      location: _pims,
    );

DonorResponse _response(ResponseStatus status) => DonorResponse(
  requestId: 'pims',
  donorUid: 'me',
  donorName: 'Sara',
  bloodGroup: BloodGroup.oNegative,
  offerBand: DistanceBand.from5to10,
  status: status,
  updatedAt: testNow,
);

class _World {
  _World({Map<String, String>? phones})
    : profiles = FakeProfileRepository({'me': _donor}, phones),
      requests = FakeRequestRepository([_pimsRequest()]),
      settings = FakeLocalSettings(
        onboardingSeen: true,
        areaHospitalId: _holyFamilyId,
      );

  final FakeProfileRepository profiles;
  final FakeRequestRepository requests;
  final FakeLocalSettings settings;
  final responses = FakeResponseRepository();
  final launched = <Uri>[];

  /// The requester confirms on their phone and shares their card.
  void confirmByRequester() {
    responses.contacts[('pims', 'me', 'req1')] = const ContactCard(
      name: 'Ali',
      phone: '+923331112222',
    );
    responses.put(_response(ResponseStatus.confirmed));
  }
}

Future<_World> _openDetail(WidgetTester tester, [_World? given]) async {
  final world = given ?? _World();
  await pumpApp(
    tester,
    auth: FakeAuthRepository(signedIn: _me),
    profiles: world.profiles,
    requests: world.requests,
    responses: world.responses,
    settings: world.settings,
    overrides: [
      urlLauncherProvider.overrideWithValue((uri) async {
        world.launched.add(uri);
        return true;
      }),
    ],
  );
  await tester.tap(find.text('PIMS'));
  await tester.pumpAndSettle();
  return world;
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await _scrollTo(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('I can help offers with my band and my own number', (
    tester,
  ) async {
    final world = await _openDetail(tester);
    await _scrollTo(tester, find.text(_consentNote));
    expect(find.text('I can help'), findsOneWidget);

    await _tap(tester, 'I can help');

    expect(world.responses.calls, ['offer pims from5to10 +923001234567']);
    expect(find.text('Waiting for confirmation'), findsOneWidget);
    expect(world.settings.offeredRequestIds, {'pims'});
  });

  testWidgets('without a phone number nothing is offered', (tester) async {
    final world = await _openDetail(tester, _World(phones: {}));
    await _tap(tester, 'I can help');

    expect(
      find.text('Add your phone number in your profile first'),
      findsOneWidget,
    );
    expect(world.responses.calls, isEmpty);
  });

  testWidgets('Not for me hides the request from For me', (tester) async {
    final world = await _openDetail(tester);
    await _tap(tester, 'Not for me');

    expect(world.settings.dismissedRequestIds, {'pims'});
    expect(find.text('PIMS'), findsNothing); // back on For me
    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();
    expect(find.text('PIMS'), findsOneWidget);
  });

  testWidgets('after confirmation the requester can be reached', (
    tester,
  ) async {
    final world = await _openDetail(tester);
    await _tap(tester, 'I can help');
    world.confirmByRequester();
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('+923331112222'));
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Call'), findsOneWidget);
    await _tap(tester, 'WhatsApp');
    expect(world.launched, [Uri.parse('https://wa.me/923331112222')]);
    await _tap(tester, 'Call');
    expect(world.launched.last, Uri.parse('tel:+923331112222'));
  });

  testWidgets('on my way, the trip banner, then I am here', (tester) async {
    final world = await _openDetail(tester);
    await _tap(tester, 'I can help');
    world.confirmByRequester();
    await tester.pumpAndSettle();

    await _tap(tester, 'On my way');
    expect(world.responses.calls.last, 'status me en_route');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Your trip to PIMS · On my way'), findsOneWidget);

    await tester.tap(find.text('Your trip to PIMS · On my way'));
    await tester.pumpAndSettle();
    await _tap(tester, "I'm here");
    expect(world.responses.calls.last, 'status me arrived');
  });

  testWidgets('cancel asks first, then cancels as the donor', (tester) async {
    final world = await _openDetail(tester);
    await _tap(tester, 'I can help');
    world.confirmByRequester();
    await tester.pumpAndSettle();

    await _tap(tester, 'Cancel my offer');
    expect(find.text('Cancel your offer?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel offer'));
    await tester.pumpAndSettle();
    expect(world.responses.calls.last, 'cancel me donor');
    expect(find.text('You cancelled your offer'), findsOneWidget);
  });

  testWidgets('a request closed mid-trip says so', (tester) async {
    final world = await _openDetail(tester);
    await _tap(tester, 'I can help');
    world.confirmByRequester();
    await tester.pumpAndSettle();
    await _tap(tester, 'On my way');

    await world.requests.close(_pimsRequest(), RequestStatus.fulfilled);
    await tester.pumpAndSettle();

    expect(find.text('This request was closed'), findsOneWidget);
    expect(find.text("I'm here"), findsNothing);
  });

  testWidgets('a declined offer cannot be made again', (tester) async {
    final world = await _openDetail(tester);
    await _tap(tester, 'I can help');
    world.responses.put(_response(ResponseStatus.declined));
    await tester.pumpAndSettle();

    expect(find.text('The requester chose another donor'), findsOneWidget);
    expect(find.text('I can help'), findsNothing);
  });

  testWidgets('a requester-only user sees no offer button', (tester) async {
    final world = _World();
    world.profiles.profiles['me'] = const UserProfile(
      uid: 'me',
      displayName: 'Sara Khan',
      role: UserRole.requester,
      available: false,
    );
    await _openDetail(tester, world);
    expect(find.text('I can help'), findsNothing);
  });
}
