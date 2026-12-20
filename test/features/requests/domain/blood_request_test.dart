import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_test/flutter_test.dart';

BloodRequest _req(
  String id,
  Urgency urgency,
  DateTime expiresAt, {
  RequestStatus status = RequestStatus.open,
  bool flagged = false,
}) => BloodRequest(
  id: id,
  requesterUid: 'u',
  bloodGroup: BloodGroup.aPositive,
  units: 2,
  hospitalId: 'h',
  hospitalName: 'Holy Family Hospital',
  urgency: urgency,
  status: status,
  verified: false,
  flagged: flagged,
  createdAt: DateTime(2026, 12, 20, 8),
  expiresAt: expiresAt,
);

void main() {
  final now = DateTime(2026, 12, 20, 12);

  test('default deadlines: critical 6 h, high 24 h, normal 72 h', () {
    expect(Urgency.critical.defaultDeadline, const Duration(hours: 6));
    expect(Urgency.high.defaultDeadline, const Duration(hours: 24));
    expect(Urgency.normal.defaultDeadline, const Duration(hours: 72));
  });

  test('deadline limits are 1 hour to 7 days', () {
    expect(NewRequest.minDeadline, const Duration(hours: 1));
    expect(NewRequest.maxDeadline, const Duration(days: 7));
    expect(NewRequest.minUnits, 1);
    expect(NewRequest.maxUnits, 10);
  });

  test('a request is live only while open and before its deadline', () {
    final r = _req('a', Urgency.high, now.add(const Duration(minutes: 1)));
    expect(r.isLiveAt(now), isTrue);
    expect(r.isLiveAt(now.add(const Duration(minutes: 2))), isFalse);
    expect(
      _req(
        'b',
        Urgency.high,
        now.add(const Duration(hours: 1)),
        status: RequestStatus.fulfilled,
      ).isLiveAt(now),
      isFalse,
    );
  });

  test('feed shows live requests, most urgent first, then soonest', () {
    final feed = BloodRequest.feed([
      _req('normal-soon', Urgency.normal, now.add(const Duration(hours: 1))),
      _req(
        'critical-late',
        Urgency.critical,
        now.add(const Duration(hours: 5)),
      ),
      _req('expired', Urgency.critical, now.subtract(const Duration(hours: 1))),
      _req(
        'critical-soon',
        Urgency.critical,
        now.add(const Duration(hours: 2)),
      ),
      _req('high', Urgency.high, now.add(const Duration(hours: 3))),
    ], now: now);

    expect(feed.map((r) => r.id), [
      'critical-soon',
      'critical-late',
      'high',
      'normal-soon',
    ]);
  });

  test('time left reads naturally', () {
    String left(Duration d) =>
        _req('a', Urgency.high, now.add(d)).timeLeftLabel(now);
    expect(left(const Duration(minutes: 45)), '45 min left');
    expect(left(const Duration(hours: 5, minutes: 10)), '5 h left');
    expect(left(const Duration(days: 2, hours: 3)), '2 days left');
    expect(left(const Duration(minutes: -5)), 'Expired');
  });

  test('flagged requests stay out of the feed', () {
    final later = now.add(const Duration(hours: 3));
    final feed = BloodRequest.feed([
      _req('ok', Urgency.high, later),
      _req('bad', Urgency.critical, later, flagged: true),
    ], now: now);
    expect(feed.map((r) => r.id), ['ok']);
  });

  test('copyWith changes only what it is given', () {
    final r = _req('a', Urgency.high, now.add(const Duration(hours: 1)));
    final v = r.copyWith(verified: true);
    expect(v.verified, isTrue);
    expect(v.flagged, isFalse);
    expect(v.status, RequestStatus.open);
    expect(
      r.copyWith(flagged: true, status: RequestStatus.cancelled).status,
      RequestStatus.cancelled,
    );
  });
}
