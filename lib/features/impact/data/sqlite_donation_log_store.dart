import 'package:bloodlink/features/impact/domain/donation_log.dart';
import 'package:sqflite/sqflite.dart';

class SqliteDonationLogStore implements DonationLogStore {
  const SqliteDonationLogStore(this._db);

  final Database _db;
  static const String _table = 'donations';

  @override
  Future<void> record(DonationEntry entry) => _db.insert(_table, {
    'request_id': entry.requestId,
    'hospital': entry.hospital,
    'donated_at': entry.donatedAt.millisecondsSinceEpoch,
    'critical': entry.critical ? 1 : 0,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  @override
  Future<List<DonationEntry>> all() async => [
    for (final row in await _db.query(_table, orderBy: 'donated_at DESC'))
      DonationEntry(
        requestId: row['request_id']! as String,
        hospital: row['hospital']! as String,
        donatedAt: DateTime.fromMillisecondsSinceEpoch(
          row['donated_at']! as int,
        ),
        critical: row['critical'] == 1,
      ),
  ];
}
