import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/matching/domain/distance_band.dart';
import 'package:bloodlink/features/matching/domain/matcher.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_test/flutter_test.dart';

const pims = GeoCoord(33.70227, 73.05253);
const cda = GeoCoord(33.71661, 73.07999);
const holyFamily = GeoCoord(33.64072, 73.05698);
final now = DateTime(2026, 12, 20, 12);

const donor = UserProfile(
  uid: 'me',
  displayName: 'Sara',
  role: UserRole.donor,
  bloodGroup: BloodGroup.oNegative,
  available: true,
);

BloodRequest req(
  String id, {
  GeoCoord? at = pims,
  BloodGroup group = BloodGroup.aPositive,
  Urgency urgency = Urgency.high,
  String owner = 'other',
  RequestStatus status = RequestStatus.open,
  Duration left = const Duration(hours: 5),
  bool flagged = false,
}) => BloodRequest(
  id: id,
  requesterUid: owner,
  bloodGroup: group,
  units: 1,
  hospitalId: 'h',
  hospitalName: 'H',
  urgency: urgency,
  status: status,
  verified: false,
  flagged: flagged,
  createdAt: now.subtract(const Duration(hours: 1)),
  expiresAt: now.add(left),
  location: at,
);

void main() {
  group('matchBlocker', () {
    UserProfile p({
      UserRole role = UserRole.donor,
      BloodGroup? group = BloodGroup.oNegative,
      bool available = true,
      DateTime? last,
    }) => UserProfile(
      uid: 'me',
      displayName: 'Sara',
      role: role,
      bloodGroup: group,
      available: available,
      lastDonationAt: last,
    );

    test('reports the first problem, in order', () {
      expect(
        matchBlocker(
          p(role: UserRole.requester),
          at: pims,
          now: now,
        ),
        MatchBlocker.notDonor,
      );
      expect(
        matchBlocker(p(group: null), at: pims, now: now),
        MatchBlocker.noBloodGroup,
      );
      expect(
        matchBlocker(p(available: false), at: pims, now: now),
        MatchBlocker.unavailable,
      );
      expect(
        matchBlocker(
          p(last: now.subtract(const Duration(days: 10))),
          at: pims,
          now: now,
        ),
        MatchBlocker.notEligible,
      );
      expect(matchBlocker(p(), at: null, now: now), MatchBlocker.noLocation);
      expect(matchBlocker(p(), at: pims, now: now), isNull);
      expect(
        matchBlocker(
          p(role: UserRole.both),
          at: pims,
          now: now,
        ),
        isNull,
      );
    });
  });

  group('findMatches', () {
    List<String> ids(List<Match> m) => [for (final x in m) x.request.id];

    test('a compatible nearby request matches with its band', () {
      final m = findMatches(
        me: donor,
        at: holyFamily,
        requests: [req('a')],
        radiusKm: 10,
        now: now,
      );
      expect(ids(m), ['a']);
      expect(m.single.distanceKm, closeTo(6.86, 0.05));
      expect(m.single.band, DistanceBand.from5to10);
    });

    test('filters out what should not reach this donor', () {
      final m = findMatches(
        me: donor,
        at: holyFamily,
        requests: [
          req('ok'),
          req('mine', owner: 'me'),
          req('no-location', at: null),
          req('closed', status: RequestStatus.fulfilled),
          req('lapsed', left: const Duration(minutes: -1)),
          req('far', at: const GeoCoord(33.9105, 73.05698)),
          req('flagged', flagged: true),
        ],
        radiusKm: 20,
        now: now,
      );
      expect(ids(m), ['ok']);
    });

    test('radius is respected', () {
      final m = findMatches(
        me: donor,
        at: holyFamily,
        requests: [req('a')],
        radiusKm: 5,
        now: now,
      );
      expect(m, isEmpty);
    });

    test('incompatible blood types are dropped', () {
      const abDonor = UserProfile(
        uid: 'me',
        displayName: 'Ali',
        role: UserRole.donor,
        bloodGroup: BloodGroup.abPositive,
        available: true,
      );
      final m = findMatches(
        me: abDonor,
        at: holyFamily,
        requests: [
          req('o', group: BloodGroup.oPositive),
          req('ab', group: BloodGroup.abPositive),
        ],
        radiusKm: 20,
        now: now,
      );
      expect(ids(m), ['ab']);
    });

    test('most urgent first, then nearest', () {
      final m = findMatches(
        me: donor,
        at: pims,
        requests: [
          req('high-far', at: holyFamily),
          req('high-near', at: cda),
          req('critical-far', at: holyFamily, urgency: Urgency.critical),
        ],
        radiusKm: 20,
        now: now,
      );
      expect(ids(m), ['critical-far', 'high-near', 'high-far']);
    });
  });
}
