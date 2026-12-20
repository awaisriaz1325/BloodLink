import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/domain/outbox_sync.dart';
import 'package:bloodlink/features/requests/domain/request_poster.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

final _now = DateTime(2026, 12, 20, 12);

NewRequest _new({
  Duration left = const Duration(hours: 6),
  String hospital = 'PIMS',
}) => NewRequest(
  requesterUid: 'me',
  bloodGroup: BloodGroup.aPositive,
  units: 2,
  hospitalId: 'h-$hospital',
  hospitalName: hospital,
  urgency: Urgency.critical,
  expiresAt: _now.add(left),
  location: const GeoCoord(33.7, 73.05),
);

void main() {
  late FakeRequestRepository requests;
  late FakePendingRequestStore store;
  late List<String> messages;
  late OutboxSync sync;

  setUp(() {
    requests = FakeRequestRepository();
    store = FakePendingRequestStore();
    messages = [];
    sync = OutboxSync(
      store: store,
      poster: RequestPoster(requests),
      clock: () => _now,
      onMessage: messages.add,
    );
  });

  test('posts a waiting request and forgets it', () async {
    await store.add(_new(), at: _now);
    await sync.flush();
    expect(requests.requests.values.single.hospitalName, 'PIMS');
    expect(await store.all(), isEmpty);
    expect(messages, ['Your request for PIMS was sent.']);
  });

  test('drops one that is about to expire, and says so', () async {
    await store.add(_new(left: const Duration(minutes: 10)), at: _now);
    await sync.flush();
    expect(requests.requests, isEmpty);
    expect(await store.all(), isEmpty);
    expect(messages, [
      'Your request for PIMS expired before it could be sent.',
    ]);
  });

  test('does not post over an open request', () async {
    await requests.create(_new(hospital: 'CDA'));
    await store.add(_new(), at: _now);
    await sync.flush();
    expect(requests.requests, hasLength(1));
    expect(await store.all(), isEmpty);
    expect(messages, [
      'Your request for PIMS was not sent: you already have an open request.',
    ]);
  });

  test('one already sent before a restart is removed quietly', () async {
    await requests.create(_new());
    await store.add(_new(), at: _now);
    await sync.flush();
    expect(requests.requests, hasLength(1));
    expect(await store.all(), isEmpty);
    expect(messages, isEmpty);
  });

  test('a failed send stays for the next try', () async {
    requests.createError = Exception('offline');
    await store.add(_new(), at: _now);
    await sync.flush();
    expect(await store.all(), hasLength(1));
    expect(messages, isEmpty);

    requests.createError = null;
    await sync.flush();
    expect(await store.all(), isEmpty);
  });

  test('two flushes at once post only once', () async {
    await store.add(_new(), at: _now);
    await Future.wait([sync.flush(), sync.flush()]);
    expect(requests.requests, hasLength(1));
  });
}
