import 'package:bloodlink/core/geo/geo_coord.dart';
import 'package:bloodlink/core/storage/app_database.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:bloodlink/features/impact/data/sqlite_donation_log_store.dart';
import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:bloodlink/features/requests/data/sqlite_pending_request_store.dart';
import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _request = NewRequest(
  requesterUid: 'me',
  bloodGroup: BloodGroup.abNegative,
  units: 3,
  hospitalId: 'islamabad-pims',
  hospitalName: 'PIMS',
  urgency: Urgency.critical,
  expiresAt: DateTime.utc(2026, 12, 20, 18, 30),
  location: const GeoCoord(33.70227, 73.05253),
);

void main() {
  sqfliteFfiInit();

  late Database db;
  setUp(() async {
    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => db.close());

  test('NewRequest survives a JSON round trip', () {
    final back = NewRequest.fromJson(_request.toJson());
    expect(back.requesterUid, 'me');
    expect(back.bloodGroup, BloodGroup.abNegative);
    expect(back.units, 3);
    expect(back.hospitalId, 'islamabad-pims');
    expect(back.hospitalName, 'PIMS');
    expect(back.urgency, Urgency.critical);
    expect(back.expiresAt, _request.expiresAt);
    expect(back.location, _request.location);
  });

  test('a corrupt row is skipped, not a crash', () async {
    await db.insert('pending_requests', {
      'payload': '{not json',
      'created_at': 1,
    });
    expect(await SqlitePendingRequestStore(db).all(), isEmpty);
  });

  test('pending requests: add, list oldest first, remove', () async {
    final store = SqlitePendingRequestStore(db);
    final first = await store.add(_request, at: DateTime(2026, 12, 20, 12));
    final second = await store.add(_request, at: DateTime(2026, 12, 20, 13));

    final all = await store.all();
    expect(all.map((p) => p.id), [first, second]);
    expect(all.first.request.hospitalName, 'PIMS');
    expect(all.first.createdAt, DateTime(2026, 12, 20, 12));

    await store.remove(first);
    expect((await store.all()).map((p) => p.id), [second]);
  });

  test('donation log: newest first, one row per request', () async {
    final log = SqliteDonationLogStore(db);
    await log.record(
      DonationEntry(
        requestId: 'r1',
        hospital: 'PIMS',
        donatedAt: DateTime(2026, 6, 1),
        critical: true,
      ),
    );
    await log.record(
      DonationEntry(
        requestId: 'r2',
        hospital: 'CDA Hospital',
        donatedAt: DateTime(2026, 12, 1),
        critical: false,
      ),
    );
    await log.record(
      DonationEntry(
        requestId: 'r1',
        hospital: 'PIMS',
        donatedAt: DateTime(2026, 6, 2),
        critical: true,
      ),
    );

    final all = await log.all();
    expect(all.map((e) => e.requestId), ['r2', 'r1']);
    expect(all.last.donatedAt, DateTime(2026, 6, 1));
    expect(all.last.critical, isTrue);
  });
}
