import 'dart:convert';

import '../../../../core/database/app_database.dart';
import '../models/product_model.dart';

class ProductOverride {
  final String recordKey;
  final int? remoteId;
  final ProductModel? product;
  final DateTime updatedAt;

  const ProductOverride({
    required this.recordKey,
    required this.remoteId,
    required this.product,
    required this.updatedAt,
  });

  bool get isDeleted => product == null;

  bool get isLocal => remoteId == null;

  factory ProductOverride.fromMap(
    Map<String, Object?> map,
  ) {
    final recordKey = map['record_key'] as String;
    final remoteId = map['remote_id'] as int?;
    final isDeleted = map['is_deleted'] == 1;

    ProductModel? product;

    if (!isDeleted) {
      final payload = jsonDecode(
        map['payload_json'] as String,
      );

      if (payload is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid product payload',
        );
      }

      product = ProductModel.fromJson(
        payload,
        recordKey: recordKey,
      );

      if (product.remoteId != remoteId) {
        throw const FormatException(
          'Product ID does not match stored ID',
        );
      }
    }

    return ProductOverride(
      recordKey: recordKey,
      remoteId: remoteId,
      product: product,
      updatedAt: DateTime.parse(
        map['updated_at'] as String,
      ),
    );
  }
}

class ProductOverrideDao {
  final AppDatabase _appDatabase;

  static const String _table = 'product_overrides';

  ProductOverrideDao(this._appDatabase);

  // Get all overrides for the current account.
  Future<List<ProductOverride>> getAll({
    required int accountId,
  }) async {
    final db = await _appDatabase.database;

    final rows = await db.query(
      _table,
      where: 'account_id = ?',
      whereArgs: [accountId],
      orderBy: 'updated_at DESC, record_key ASC',
    );

    return rows.map(ProductOverride.fromMap).toList();
  }

  // Get a single product override.
  Future<ProductOverride?> getOverride({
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

    return ProductOverride.fromMap(rows.first);
  }

  // Save a new product or update an existing product.
  Future<void> saveProduct({
    required int accountId,
    required ProductModel product,
  }) async {
    _validateIdentity(
      product.recordKey,
      product.remoteId,
    );

    await _upsert({
      'account_id': accountId,
      'record_key': product.recordKey,
      'remote_id': product.remoteId,
      'payload_json': jsonEncode(product.toJson()),
      'is_deleted': 0,
      'updated_at': DateTime.now()
          .toUtc()
          .toIso8601String(),
    });
  }

  // Mark a product as deleted.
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

  // Validate local and remote product identities.
  void _validateIdentity(
    String recordKey,
    int? remoteId,
  ) {
    if (remoteId != null) {
      if (remoteId <= 0 ||
          recordKey != 'remote:$remoteId') {
        throw ArgumentError(
          'Invalid remote product identity',
        );
      }
    } else {
      if (!recordKey.startsWith('local:') ||
          recordKey.length <= 'local:'.length) {
        throw ArgumentError(
          'Invalid local product identity',
        );
      }
    }
  }
}