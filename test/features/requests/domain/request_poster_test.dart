import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/domain/request_poster.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fakes.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);

  NewRequest fresh() => NewRequest(
    requesterUid: 'bob',
    bloodGroup: BloodGroup.oNegative,
    units: 1,
    hospitalId: 'h2',
    hospitalName: 'H2',
    urgency: Urgency.high,
    expiresAt: now.add(const Duration(hours: 24)),
    location: const GeoCoord(33.6, 73.0),
  );

  test(
    'a lock left on a request an admin closed is cleared, then it posts',
    () async {
      final repo = FakeRequestRepository([
        BloodRequest(
          id: 'old',
          requesterUid: 'bob',
          bloodGroup: BloodGroup.aPositive,
          units: 2,
          hospitalId: 'h',
          hospitalName: 'H',
          urgency: Urgency.critical,
          status: RequestStatus.fulfilled,
          verified: true,
          createdAt: now,
          expiresAt: now.add(const Duration(hours: 3)),
        ),
      ]);
      repo.locks['bob'] = 'old'; // the admin's close left it behind

      final outcome = await RequestPoster(repo).post(fresh(), now: now);

      expect(outcome, isA<Posted>());
      expect(repo.requests['old']!.status, RequestStatus.fulfilled);
    },
  );
}
