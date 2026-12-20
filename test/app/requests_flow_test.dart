import 'package:bloodlink/core/time/clock.dart';
import 'package:bloodlink/features/auth/domain/app_user.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bloodlink/features/responses/presentation/donor_response_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump_app.dart';

const _me = AppUser(uid: 'me', email: 'me@example.com');
const _myProfile = UserProfile(
  uid: 'me',
  displayName: 'Sara',
  role: UserRole.both,
  bloodGroup: BloodGroup.bPositive,
  available: true,
);

BloodRequest _request(
  String id, {
  String owner = 'someone',
  Urgency urgency = Urgency.high,
  Duration left = const Duration(hours: 3),
  BloodGroup group = BloodGroup.aPositive,
  String hospital = 'Holy Family Hospital',
}) => BloodRequest(
  id: id,
  requesterUid: owner,
  bloodGroup: group,
  units: 2,
  hospitalId: 'h-$id',
  hospitalName: hospital,
  urgency: urgency,
  status: RequestStatus.open,
  verified: false,
  createdAt: testNow.subtract(const Duration(hours: 1)),
  expiresAt: testNow.add(left),
);

/// Pumps a signed-in donor. Phase 2's feed tests look at "All"; the
/// matching tests in matching_flow_test.dart cover "For me".
Future<void> _pumpSignedIn(
  WidgetTester tester, {
  FakeRequestRepository? requests,
  FakeProfileRepository? profiles,
  DateTime Function()? clock,
}) async {
  await pumpApp(
    tester,
    auth: FakeAuthRepository(signedIn: _me),
    profiles: profiles ?? FakeProfileRepository({'me': _myProfile}),
    requests: requests,
    clock: clock,
  );
  await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
  await tester.pumpAndSettle();
}

/// The test window is short, so lazily built lists may need a scroll.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
}

Future<void> _openDrawerItem(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Open navigation menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  group('feed', () {
    testWidgets('shows open requests, most urgent first', (tester) async {
      await _pumpSignedIn(
        tester,
        requests: FakeRequestRepository([
          _request('normal', urgency: Urgency.normal, hospital: 'CDA Hospital'),
          _request('critical', urgency: Urgency.critical, hospital: 'PIMS'),
          _request(
            'gone',
            left: const Duration(minutes: -5),
            hospital: 'Old Hospital',
          ),
        ]),
      );

      final critical = tester.getTopLeft(find.text('PIMS'));
      final normal = tester.getTopLeft(find.text('CDA Hospital'));
      expect(critical.dy, lessThan(normal.dy));
      expect(find.text('Old Hospital'), findsNothing);
      expect(find.text('Critical'), findsOneWidget);
    });

    testWidgets('a request disappears when its deadline passes', (
      tester,
    ) async {
      var now = testNow;
      await _pumpSignedIn(
        tester,
        clock: () => now,
        requests: FakeRequestRepository([
          _request('soon', left: const Duration(minutes: 20)),
        ]),
      );
      expect(find.text('Holy Family Hospital'), findsOneWidget);
      expect(find.text('20 min left'), findsOneWidget);

      now = testNow.add(const Duration(minutes: 21));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      container.read(nowProvider.notifier).tick();
      await tester.pumpAndSettle();

      expect(find.text('Holy Family Hospital'), findsNothing);
      expect(find.text('No open requests'), findsOneWidget);
    });

    testWidgets('a load error offers a retry', (tester) async {
      await _pumpSignedIn(
        tester,
        requests: FakeRequestRepository()..feedError = Exception('offline'),
      );
      expect(find.text('Could not load requests'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('tapping a card opens its detail with a Hero badge', (
      tester,
    ) async {
      await _pumpSignedIn(
        tester,
        requests: FakeRequestRepository([_request('r1')]),
      );
      final cardHero = find.byWidgetPredicate(
        (w) => w is Hero && w.tag == 'request-badge-r1',
      );
      expect(cardHero, findsOneWidget);

      await tester.tap(find.text('Holy Family Hospital'));
      await tester.pumpAndSettle();

      expect(find.text('2 units of A+'), findsOneWidget);
      expect(find.text('Not yet verified by hospital staff'), findsOneWidget);
      await _scrollTo(tester, find.byType(DonorResponsePanel));
      expect(find.text('Mark fulfilled'), findsNothing);
      expect(cardHero, findsOneWidget); // now on the detail screen
    });
  });

  group('posting', () {
    testWidgets('empty form explains what is missing', (tester) async {
      final requests = FakeRequestRepository();
      await _pumpSignedIn(tester, requests: requests);
      await tester.tap(find.text('New request'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Post request'));
      await tester.tap(find.text('Post request'));
      await tester.pumpAndSettle();

      expect(find.text('Choose a blood group'), findsOneWidget);
      expect(find.text('Choose a hospital'), findsOneWidget);
      expect(requests.requests, isEmpty);
    });

    testWidgets('posts a request and opens it', (tester) async {
      final requests = FakeRequestRepository();
      await _pumpSignedIn(tester, requests: requests);
      await tester.tap(find.text('New request'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('O-'));
      await tester.tap(find.byTooltip('More units'));
      await tester.tap(find.byTooltip('More units'));
      await tester.tap(find.text('Choose hospital'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'holy');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Holy Family Hospital'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Critical'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Needed by 20 Dec, 6:00 pm'), findsOneWidget);

      await tester.ensureVisible(find.text('Post request'));
      await tester.tap(find.text('Post request'));
      await tester.pumpAndSettle();

      final posted = requests.requests.values.single;
      expect(posted.requesterUid, 'me');
      expect(posted.bloodGroup, BloodGroup.oNegative);
      expect(posted.units, 3);
      expect(posted.hospitalId, 'rawalpindi-holy-family-hospital');
      expect(posted.urgency, Urgency.critical);
      expect(posted.expiresAt, testNow.add(const Duration(hours: 6)));
      expect(requests.locks['me'], posted.id);
      // Detail of the new request, with owner actions.
      expect(find.text('3 units of O-'), findsOneWidget);
      await _scrollTo(tester, find.text('Mark fulfilled'));
    });

    testWidgets('a second open request is blocked', (tester) async {
      await _pumpSignedIn(
        tester,
        requests: FakeRequestRepository([_request('mine', owner: 'me')]),
      );
      await tester.tap(find.text('New request'));
      await tester.pumpAndSettle();

      expect(find.text('You already have an open request'), findsOneWidget);
      await tester.ensureVisible(find.text('Post request'));
      final post = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Post request'),
      );
      expect(post.onPressed, isNull);
    });

    testWidgets('an expired own request is closed so a new one can post', (
      tester,
    ) async {
      final requests = FakeRequestRepository([
        _request('old', owner: 'me', left: const Duration(minutes: -30)),
      ]);
      await _pumpSignedIn(tester, requests: requests);
      await tester.tap(find.text('New request'));
      await tester.pumpAndSettle();
      expect(find.text('You already have an open request'), findsNothing);

      await tester.tap(find.text('A+'));
      await tester.tap(find.text('Choose hospital'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CDA Hospital'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Post request'));
      await tester.tap(find.text('Post request'));
      await tester.pumpAndSettle();

      expect(requests.requests['old']!.status, RequestStatus.expired);
      expect(requests.requests, hasLength(2));
      expect(requests.locks['me'], isNot('old'));
    });
  });

  group('owner actions', () {
    testWidgets('mark fulfilled closes the request and frees the lock', (
      tester,
    ) async {
      final requests = FakeRequestRepository([_request('mine', owner: 'me')]);
      await _pumpSignedIn(tester, requests: requests);
      expect(find.text('Your request'), findsOneWidget);
      await tester.tap(find.text('Holy Family Hospital'));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Mark fulfilled'));
      await tester.tap(find.text('Mark fulfilled'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Mark fulfilled').last,
      );
      await tester.pumpAndSettle();

      expect(requests.requests['mine']!.status, RequestStatus.fulfilled);
      expect(requests.locks, isEmpty);
      expect(find.text('Fulfilled'), findsOneWidget);
    });

    testWidgets('cancel asks first and can be backed out of', (tester) async {
      final requests = FakeRequestRepository([_request('mine', owner: 'me')]);
      await _pumpSignedIn(tester, requests: requests);
      await tester.tap(find.text('Holy Family Hospital'));
      await tester.pumpAndSettle();

      await _scrollTo(tester, find.text('Cancel request'));
      await tester.tap(find.text('Cancel request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep it open'));
      await tester.pumpAndSettle();
      expect(requests.requests['mine']!.status, RequestStatus.open);
    });
  });

  group('tabs and drawer', () {
    testWidgets('each tab opens', (tester) async {
      await _pumpSignedIn(tester);
      for (final (tab, text) in [
        ('Radar', 'Set your location to see matches'),
        ('Donate', 'Available to donate'),
        ('Impact', 'Your impact will show here'),
        ('Requests', 'No open requests'),
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(tab),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(text), findsOneWidget, reason: tab);
      }
    });

    testWidgets('Donate tab switches availability', (tester) async {
      final profiles = FakeProfileRepository({'me': _myProfile});
      await _pumpSignedIn(tester, profiles: profiles);
      await tester.tap(find.text('Donate'));
      await tester.pumpAndSettle();
      expect(
        find.text('Final eligibility is decided by the blood bank.'),
        findsOneWidget,
      );

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(profiles.profiles['me']!.available, isFalse);
      expect(find.text('You will not receive requests.'), findsOneWidget);
    });

    testWidgets('Hospitals lists the curated set with attribution', (
      tester,
    ) async {
      await _pumpSignedIn(tester);
      await _openDrawerItem(tester, 'Hospitals');

      expect(find.text('Islamabad'), findsOneWidget);
      expect(
        find.text('Pakistan Institute of Medical Sciences (PIMS)'),
        findsOneWidget,
      );
      await _scrollTo(tester, find.text('Rawalpindi'));
      await _scrollTo(tester, find.text('Holy Family Hospital'));
      await _scrollTo(
        tester,
        find.textContaining('© OpenStreetMap contributors'),
      );
      expect(
        find.textContaining('© OpenStreetMap contributors'),
        findsOneWidget,
      );
    });

    testWidgets('Help explains privacy', (tester) async {
      await _pumpSignedIn(tester);
      await _openDrawerItem(tester, 'Help');
      await tester.tap(find.text('Who can see my phone number?'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Requests never include your name'),
        findsOneWidget,
      );
    });
  });
}
