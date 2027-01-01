import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';

class FavoriteEntry {
  final String productKey;
  final DateTime createdAt;

  const FavoriteEntry({
    required this.productKey,
    required this.createdAt,
  });

  factory FavoriteEntry.fromMap(
    Map<String, Object?> map,
  ) {
    return FavoriteEntry(
      productKey: map['product_key'] as String,
      createdAt: DateTime.parse(
        map['created_at'] as String,
      ),
    );
  }
}

class FavoritesDao {
  final AppDatabase _appDatabase;

  static const String _table = 'favorites';

  FavoritesDao(this._appDatabase);

  // Get all favorites for the current account.
  Future<List<FavoriteEntry>> getAll({
    required int accountId,
  }) async {
    _validateAccount(accountId);

    final db = await _appDatabase.database;

    final rows = await db.query(
      _table,
      where: 'account_id = ?',
      whereArgs: [accountId],
      orderBy: 'created_at DESC, product_key ASC',
    );

    return rows.map(FavoriteEntry.fromMap).toList();
  }

  // Check whether a product is a favorite.
  Future<bool> isFavorite({
    required int accountId,
    required String productKey,
  }) async {
    _validateIdentity(accountId, productKey);

    final db = await _appDatabase.database;

    final rows = await db.query(
      _table,
      columns: ['product_key'],
      where: 'account_id = ? AND product_key = ?',
      whereArgs: [accountId, productKey],
      limit: 1,
    );

    return rows.isNotEmpty;
  }

  // Add a product to favorites.
  Future<void> addFavorite({
    required int accountId,
    required String productKey,
  }) async {
    _validateIdentity(accountId, productKey);

    final db = await _appDatabase.database;

    await db.insert(
      _table,
      {
        'account_id': accountId,
        'product_key': productKey,
        'created_at': DateTime.now()
            .toUtc()
            .toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // Remove a product from favorites.
  Future<void> removeFavorite({
    required int accountId,
    required String productKey,
  }) async {
    _validateIdentity(accountId, productKey);

    final db = await _appDatabase.database;

    await db.delete(
      _table,
      where: 'account_id = ? AND product_key = ?',
      whereArgs: [accountId, productKey],
    );
  }

  // Toggle a product's favorite status atomically.
  Future<bool> toggleFavorite({
    required int accountId,
    required String productKey,
  }) async {
    _validateIdentity(accountId, productKey);

    final db = await _appDatabase.database;

    return db.transaction<bool>((txn) async {
      final rows = await txn.query(
        _table,
        columns: ['product_key'],
        where: 'account_id = ? AND product_key = ?',
        whereArgs: [accountId, productKey],
        limit: 1,
      );

      if (rows.isNotEmpty) {
        await txn.delete(
          _table,
          where: 'account_id = ? AND product_key = ?',
          whereArgs: [accountId, productKey],
        );

        return false;
      }

      await txn.insert(
        _table,
        {
          'account_id': accountId,
          'product_key': productKey,
          'created_at': DateTime.now()
              .toUtc()
              .toIso8601String(),
        },
      );

      return true;
    });
  }

  void _validateAccount(int accountId) {
    if (accountId <= 0) {
      throw ArgumentError(
        'Invalid account ID',
      );
    }
  }

  void _validateIdentity(
    int accountId,
    String productKey,
  ) {
    _validateAccount(accountId);

    if (productKey.startsWith('remote:')) {
      final id = int.tryParse(
        productKey.substring('remote:'.length),
      );

      if (id == null ||
          id <= 0 ||
          productKey != 'remote:$id') {
        throw ArgumentError(
          'Invalid remote product key',
        );
      }

      return;
    }

    if (productKey.startsWith('local:') &&
        productKey.length > 'local:'.length) {
      return;
    }

    throw ArgumentError(
      'Invalid product key',
    );
  }
}