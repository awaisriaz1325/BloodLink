import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The app's on-device SQLite database: requests waiting to send, the
/// donor's own donation history and the cached hospital list. Nothing
/// here is synced anywhere.
abstract final class AppDatabase {
  static const String fileName = 'bloodlink.db';

  /// 2 added the hospital cache (Phase 6).
  static const int version = 2;

  /// [factory] and [path] let tests use an in-memory database.
  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    return f.openDatabase(
      path ?? p.join(await f.getDatabasesPath(), fileName),
      options: OpenDatabaseOptions(
        version: version,
        onCreate: _create,
        onUpgrade: _upgrade,
      ),
    );
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE pending_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        payload TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE donations (
        request_id TEXT PRIMARY KEY,
        hospital TEXT NOT NULL,
        donated_at INTEGER NOT NULL,
        critical INTEGER NOT NULL
      )''');
    await _createHospitalCache(db);
  }

  static Future<void> _upgrade(Database db, int from, int to) async {
    if (from < 2) await _createHospitalCache(db);
  }

  /// One row: the last list fetched from OpenStreetMap, as JSON.
  static Future<void> _createHospitalCache(Database db) => db.execute('''
      CREATE TABLE hospital_cache (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        payload TEXT NOT NULL,
        fetched_at INTEGER NOT NULL
      )''');
}
