import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The app's on-device SQLite database: requests waiting to send and the
/// donor's own donation history. Nothing here is synced anywhere.
abstract final class AppDatabase {
  static const String fileName = 'bloodlink.db';
  static const int version = 1;

  /// [factory] and [path] let tests use an in-memory database.
  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    return f.openDatabase(
      path ?? p.join(await f.getDatabasesPath(), fileName),
      options: OpenDatabaseOptions(version: version, onCreate: _create),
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
  }
}
