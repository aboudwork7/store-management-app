import 'dart:convert';

import '../../../../core/database/app_database.dart';
import '../models/user_model.dart';

class UserOverride {
  final String recordKey;
  final int? remoteId;
  final UserModel? user;
  final DateTime updatedAt;

  const UserOverride({
    required this.recordKey,
    required this.remoteId,
    required this.user,
    required this.updatedAt,
  });

  bool get isDeleted => user == null;

  bool get isLocal => remoteId == null;

  factory UserOverride.fromMap(
    Map<String, Object?> map,
  ) {
    final recordKey = map['record_key'] as String;
    final remoteId = map['remote_id'] as int?;
    final isDeleted = map['is_deleted'] == 1;

    UserModel? user;

    if (!isDeleted) {
      final payload = jsonDecode(
        map['payload_json'] as String,
      );

      if (payload is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid user payload',
        );
      }

      user = UserModel.fromJson(
        payload,
        recordKey: recordKey,
      );

      if (user.remoteId != remoteId) {
        throw const FormatException(
          'User ID does not match stored ID',
        );
      }
    }

    return UserOverride(
      recordKey: recordKey,
      remoteId: remoteId,
      user: user,
      updatedAt: DateTime.parse(
        map['updated_at'] as String,
      ),
    );
  }
}

class UserOverrideDao {
  final AppDatabase _appDatabase;

  static const String _table = 'user_overrides';

  UserOverrideDao(this._appDatabase);

  // Get all user overrides for the current account.
  Future<List<UserOverride>> getAll({
    required int accountId,
  }) async {
    final db = await _appDatabase.database;

    final rows = await db.query(
      _table,
      where: 'account_id = ?',
      whereArgs: [accountId],
      orderBy: 'updated_at DESC, record_key ASC',
    );

    return rows.map(UserOverride.fromMap).toList();
  }

  // Get a single user override.
  Future<UserOverride?> getOverride({
    required int accountId,
    required String recordKey,
  }) async {
    final db = await _appDatabase.database;

    final rows = await db.query(
      _table,
      where: 'account_id = ? AND record_key = ?',
      whereArgs: [accountId, recordKey],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return UserOverride.fromMap(rows.first);
  }

  // Save a new or updated user.
  Future<void> saveUser({
    required int accountId,
    required UserModel user,
  }) async {
    _validateIdentity(user.recordKey, user.remoteId);

    await _upsert({
      'account_id': accountId,
      'record_key': user.recordKey,
      'remote_id': user.remoteId,
      'payload_json': jsonEncode(user.toJson()),
      'is_deleted': 0,
      'updated_at': DateTime.now()
          .toUtc()
          .toIso8601String(),
    });
  }

  // Mark a user as deleted.
  Future<void> markDeleted({
    required int accountId,
    required String recordKey,
    required int? remoteId,
  }) async {
    _validateIdentity(recordKey, remoteId);

    await _upsert({
      'account_id': accountId,
      'record_key': recordKey,
      'remote_id': remoteId,
      'payload_json': '{}',
      'is_deleted': 1,
      'updated_at': DateTime.now()
          .toUtc()
          .toIso8601String(),
    });
  }

  // Remove a local override.
  Future<void> removeOverride({
    required int accountId,
    required String recordKey,
  }) async {
    final db = await _appDatabase.database;

    await db.delete(
      _table,
      where: 'account_id = ? AND record_key = ?',
      whereArgs: [accountId, recordKey],
    );
  }

  // Insert or update an override atomically.
  Future<void> _upsert(
    Map<String, Object?> values,
  ) async {
    final db = await _appDatabase.database;

    await db.transaction((txn) async {
      final updatedRows = await txn.update(
        _table,
        values,
        where: 'account_id = ? AND record_key = ?',
        whereArgs: [
          values['account_id'],
          values['record_key'],
        ],
      );

      if (updatedRows == 0) {
        await txn.insert(
          _table,
          values,
        );
      }
    });
  }

  // Validate local and remote user identities.
  void _validateIdentity(
    String recordKey,
    int? remoteId,
  ) {
    if (remoteId != null) {
      if (remoteId <= 0 ||
          recordKey != 'remote:$remoteId') {
        throw ArgumentError(
          'Invalid remote user identity',
        );
      }
    } else {
      if (!recordKey.startsWith('local:') ||
          recordKey.length <= 'local:'.length) {
        throw ArgumentError(
          'Invalid local user identity',
        );
      }
    }
  }
}