import 'dart:convert';

import 'package:bloodlink/features/requests/domain/blood_request.dart';
import 'package:bloodlink/features/requests/domain/pending_request_store.dart';
import 'package:sqflite/sqflite.dart';

class SqlitePendingRequestStore implements PendingRequestStore {
  const SqlitePendingRequestStore(this._db);

  final Database _db;
  static const String _table = 'pending_requests';

  @override
  Future<List<PendingRequest>> all() async {
    final rows = await _db.query(_table, orderBy: 'created_at, id');
    return [for (final row in rows) ?_parse(row)];
  }

  /// A row this version can't read is skipped rather than crashing.
  static PendingRequest? _parse(Map<String, Object?> row) {
    try {
      return PendingRequest(
        id: row['id']! as int,
        request: NewRequest.fromJson(
          jsonDecode(row['payload']! as String) as Map<String, Object?>,
        ),
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          row['created_at']! as int,
        ),
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<int> add(NewRequest request, {required DateTime at}) =>
      _db.insert(_table, {
        'payload': jsonEncode(request.toJson()),
        'created_at': at.millisecondsSinceEpoch,
      });

  @override
  Future<void> remove(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);
}
