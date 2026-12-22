import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._()
      : _factory = null,
        _path = null;

  /// Opens [path] with [factory] instead of the platform default, so tests can
  /// run against an in-memory database (for example `sqflite_common_ffi`).
  AppDatabase.withFactory(DatabaseFactory factory, String path)
      : _factory = factory,
        _path = path;

  static final AppDatabase instance = AppDatabase._();

  static const int schemaVersion = 2;

  final DatabaseFactory? _factory;
  final String? _path;
  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    final factory = _factory ?? databaseFactory;
    final path = _path ?? '${await factory.getDatabasesPath()}/shield_app.db';
    _database = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await createCircleTables(db);
          }
        },
        onCreate: (db, version) async {
          await createCoreTables(db);
          await createCircleTables(db);
        },
      ),
    );

    return _database!;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  /// Version 1 schema: contacts, incident log and key/value settings.
  static Future<void> createCoreTables(DatabaseExecutor db) async {
    await db.execute('''
          CREATE TABLE trusted_contacts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            phone TEXT NOT NULL,
            relationship TEXT NOT NULL,
            priority INTEGER NOT NULL,
            prefers_call INTEGER NOT NULL
          )
        ''');

    await db.execute('''
          CREATE TABLE incident_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            mode TEXT NOT NULL,
            summary TEXT NOT NULL,
            location_text TEXT,
            created_at TEXT NOT NULL
          )
        ''');

    await db.execute('''
          CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
  }

  /// Safety Circles (added in schema v2). Membership rows are removed
  /// automatically when a circle or a contact is deleted.
  static Future<void> createCircleTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE safety_circles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        use_full_panic INTEGER NOT NULL,
        use_alert_family INTEGER NOT NULL,
        use_journey INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE circle_members (
        circle_id INTEGER NOT NULL
          REFERENCES safety_circles(id) ON DELETE CASCADE,
        contact_id INTEGER NOT NULL
          REFERENCES trusted_contacts(id) ON DELETE CASCADE,
        PRIMARY KEY (circle_id, contact_id)
      )
    ''');
  }
}
