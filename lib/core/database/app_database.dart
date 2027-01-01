import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'database_migrations.dart';

class AppDatabase {
  static const String _databaseName = 'store.db';

  final DatabaseFactory _factory;
  final String? databasePath;

  Future<Database>? _databaseFuture;

  AppDatabase({
    DatabaseFactory? factory,
    this.databasePath,
  }) : _factory = factory ?? databaseFactory;

  Future<Database> get database {
    return _databaseFuture ??= _openDatabase();
  }

  Future<Database> _openDatabase() async {
    try {
      final path = databasePath ??
          join(
            await _factory.getDatabasesPath(),
            _databaseName,
          );

      return await _factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: DatabaseMigrations.schemaVersion,
          onConfigure: DatabaseMigrations.onConfigure,
          onCreate: DatabaseMigrations.onCreate,
          onUpgrade: DatabaseMigrations.onUpgrade,
          onDowngrade: DatabaseMigrations.onDowngrade,
        ),
      );
    } catch (_) {
      _databaseFuture = null;
      rethrow;
    }
  }

  Future<void> initialize() async {
    await database;
  }

  Future<void> close() async {
    final future = _databaseFuture;

    if (future == null) return;

    final db = await future;

    await db.close();

    _databaseFuture = null;
  }
}