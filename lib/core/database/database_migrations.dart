import 'package:sqflite/sqflite.dart';

import 'database_tables.dart';

class DatabaseMigrations {
  DatabaseMigrations._();

  static const int schemaVersion = 1;

  static Future<void> onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> onCreate(
    Database db,
    int version,
  ) async {
    final batch = db.batch();

    for (final statement in DatabaseTables.createStatements) {
      batch.execute(statement);
    }

    await batch.commit(noResult: true);
  }

  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    throw UnsupportedError(
      'No migration available from '
      '$oldVersion to $newVersion',
    );
  }

  static Future<void> onDowngrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    throw UnsupportedError(
      'Database downgrade is not supported',
    );
  }
}