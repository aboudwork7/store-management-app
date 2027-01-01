import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_tables.dart';

import '../models/todo_model.dart';

// Local todo override record.

class TodoOverride {
  final String recordKey;
  final int? remoteId;
  final String userKey;
  final TodoModel? todo;
  final bool isDeleted;
  final DateTime updatedAt;

  const TodoOverride({
    required this.recordKey,
    required this.remoteId,
    required this.userKey,
    required this.todo,
    required this.isDeleted,
    required this.updatedAt,
  });

  factory TodoOverride.fromMap(
    Map<String, Object?> map,
  ) {
    final recordKey = map['record_key'] as String;
    final remoteId = map['remote_id'] as int?;
    final userKey = map['user_key'] as String;

    final isDeleted = map['is_deleted'] == 1;

    final updatedAt = DateTime.parse(
      map['updated_at'] as String,
    ).toUtc();

    TodoModel? todo;

    // Deleted records only need their identity.

    if (!isDeleted) {
      final payload = jsonDecode(
        map['payload_json'] as String,
      );

      if (payload is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid todo override payload',
        );
      }

      todo = TodoModel.fromOverride(
        recordKey: recordKey,
        remoteId: remoteId,
        userKey: userKey,
        payload: payload,
      );
    }

    return TodoOverride(
      recordKey: recordKey,
      remoteId: remoteId,
      userKey: userKey,
      todo: todo,
      isDeleted: isDeleted,
      updatedAt: updatedAt,
    );
  }
}

// Todo override DAO.

class TodoOverrideDao {
  final AppDatabase _appDatabase;

  TodoOverrideDao(this._appDatabase);

  static const String _table =
      DatabaseTables.todoOverrides;

  // Validate the current account.

  void _validateAccount(int accountId) {
    if (accountId <= 0) {
      throw ArgumentError.value(
        accountId,
        'accountId',
        'Account ID must be positive',
      );
    }
  }

  // Get all local overrides for the account.

  Future<List<TodoOverride>> getAll({
    required int accountId,
  }) async {
    _validateAccount(accountId);

    final db = await _appDatabase.database;

    final rows = await db.query(
      _table,

      where: 'account_id = ?',

      whereArgs: [accountId],

      orderBy: 'updated_at DESC, record_key ASC',
    );

    return List<TodoOverride>.unmodifiable(
      rows.map(TodoOverride.fromMap),
    );
  }

  // Get a single local override.

  Future<TodoOverride?> getByKey({
    required int accountId,
    required String recordKey,
  }) async {
    _validateAccount(accountId);

    final db = await _appDatabase.database;

    final rows = await db.query(
      _table,

      where: 'account_id = ? AND record_key = ?',

      whereArgs: [
        accountId,
        recordKey,
      ],

      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return TodoOverride.fromMap(rows.first);
  }

  // Create or update a todo locally.

  Future<void> saveTodo({
    required int accountId,
    required TodoModel todo,
  }) async {
    _validateAccount(accountId);

    final db = await _appDatabase.database;

    await db.insert(
      _table,

      {
        'account_id': accountId,
        'record_key': todo.recordKey,
        'remote_id': todo.remoteId,
        'user_key': todo.userKey,

        'payload_json': jsonEncode(
          todo.toPayload(),
        ),

        'is_deleted': 0,

        'updated_at':
            DateTime.now().toUtc().toIso8601String(),
      },

      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Delete a todo.

  Future<void> deleteTodo({
    required int accountId,
    required TodoModel todo,
  }) async {
    _validateAccount(accountId);

    final db = await _appDatabase.database;

    // Permanently delete locally created todos.

    if (todo.isLocalOnly) {
      await db.delete(
        _table,

        where: 'account_id = ? AND record_key = ?',

        whereArgs: [
          accountId,
          todo.recordKey,
        ],
      );

      return;
    }

    // Mark remote todos as deleted locally.

    await db.insert(
      _table,

      {
        'account_id': accountId,
        'record_key': todo.recordKey,
        'remote_id': todo.remoteId,
        'user_key': todo.userKey,

        'payload_json': '{}',

        'is_deleted': 1,

        'updated_at':
            DateTime.now().toUtc().toIso8601String(),
      },

      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}