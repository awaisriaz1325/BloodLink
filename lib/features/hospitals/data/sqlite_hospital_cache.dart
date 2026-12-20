import 'dart:convert';

import 'package:bloodlink/features/hospitals/domain/hospital.dart';
import 'package:sqflite/sqflite.dart';

typedef CachedHospitals = ({List<Hospital> hospitals, DateTime fetchedAt});

abstract interface class HospitalCache {
  Future<CachedHospitals?> read();
  Future<void> write(List<Hospital> hospitals, DateTime fetchedAt);
}

class SqliteHospitalCache implements HospitalCache {
  SqliteHospitalCache(this._db);

  final Database _db;

  @override
  Future<CachedHospitals?> read() async {
    final rows = await _db.query('hospital_cache', where: 'id = 1');
    if (rows.isEmpty) return null;
    final list = jsonDecode(rows.single['payload']! as String) as List<dynamic>;
    return (
      hospitals: [
        for (final h in list) Hospital.fromJson(h as Map<String, dynamic>),
      ],
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(
        rows.single['fetched_at']! as int,
        isUtc: true,
      ),
    );
  }

  @override
  Future<void> write(List<Hospital> hospitals, DateTime fetchedAt) =>
      _db.insert('hospital_cache', {
        'id': 1,
        'payload': jsonEncode([for (final h in hospitals) h.toJson()]),
        'fetched_at': fetchedAt.toUtc().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
}
