import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/share/domain/request_share_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);
  final r = BloodRequest(
    id: 'r1',
    requesterUid: 'secret-uid',
    bloodGroup: BloodGroup.aPositive,
    units: 2,
    hospitalId: 'h',
    hospitalName: 'Holy Family Hospital',
    urgency: Urgency.critical,
    status: RequestStatus.open,
    verified: false,
    createdAt: now,
    expiresAt: now.add(const Duration(hours: 5)),
    location: const GeoCoord(33.64, 73.05),
  );

  test('share text has the request, not any person or contact detail', () {
    final text = requestShareText(r, now: now);
    expect(text, contains('A+, 2 units at Holy Family Hospital'));
    expect(text, contains('Critical'));
    expect(text, contains('5 h left'));
    expect(text, isNot(contains('secret-uid')));
    expect(text, isNot(RegExp(r'\d{7,}')));
    expect(text, isNot(contains('33.64')));
  });

  test('a single unit is not pluralised', () {
    final one = BloodRequest(
      id: r.id,
      requesterUid: r.requesterUid,
      bloodGroup: r.bloodGroup,
      units: 1,
      hospitalId: r.hospitalId,
      hospitalName: r.hospitalName,
      urgency: r.urgency,
      status: r.status,
      verified: false,
      createdAt: r.createdAt,
      expiresAt: r.expiresAt,
    );
    expect(requestShareText(one, now: now), contains('1 unit at'));
  });
}
