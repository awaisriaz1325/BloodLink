import 'package:bloodlink/features/impact/domain/impact.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/profile/domain/user_profile.dart';
import 'package:bloodlink/features/profile/domain/user_role.dart';
import 'package:flutter_test/flutter_test.dart';

UserProfile _p({int donations = 0, int critical = 0}) => UserProfile(
  uid: 'u',
  displayName: 'Sara',
  role: UserRole.donor,
  bloodGroup: BloodGroup.oNegative,
  donationCount: donations,
  criticalCount: critical,
);

void main() {
  test('no donations yet', () {
    final i = Impact.of(_p());
    expect(i.donations, 0);
    expect(i.livesUpTo, 0);
    expect(i.earned, isEmpty);
    expect(i.locked, ImpactBadge.values);
  });

  test('three donations', () {
    final i = Impact.of(_p(donations: 3));
    expect(i.livesUpTo, 9);
    expect(i.earned, [ImpactBadge.firstDonation, ImpactBadge.regular]);
    expect(i.locked, contains(ImpactBadge.hero));
  });

  test('critical responder', () {
    final i = Impact.of(_p(donations: 1, critical: 1));
    expect(i.earned, contains(ImpactBadge.criticalResponder));
  });

  test('badge names and thresholds', () {
    expect(ImpactBadge.champion.title, 'Champion');
    expect(ImpactBadge.champion.threshold, 10);
  });
}
