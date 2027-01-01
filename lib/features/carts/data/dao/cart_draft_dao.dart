import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_tables.dart';
import '../../../../core/errors/exceptions.dart';

import '../../domain/cart_validator.dart';
import '../models/cart_draft_model.dart';
import '../models/cart_item_model.dart';

class CartDraftValidationException implements Exception {
  final List<CartValidationIssue> issues;

  CartDraftValidationException(
    List<CartValidationIssue> issues,
  ) : issues = List.unmodifiable(issues);
}

class CartDraftDao {
  final AppDatabase _appDatabase;

  CartDraftDao(this._appDatabase);

  // Get all local cart drafts for the current account.
  Future<List<CartDraftModel>> getAll({
    required int accountId,
    CartDraftStatus? status,
  }) async {
    _validateAccount(accountId);

    final db = await _appDatabase.database;

    final where = status == null
        ? 'account_id = ?'
        : 'account_id = ? AND status = ?';

    final args = <Object?>[
      accountId,
      if (status != null) status.name,
    ];

    return db.transaction((txn) async {
      final draftRows = await txn.query(
        DatabaseTables.cartDrafts,
        where: where,
        whereArgs: args,
        orderBy: 'updated_at DESC, id DESC',
      );

      if (draftRows.isEmpty) {
        return <CartDraftModel>[];
      }

      // Load all items belonging to the account.
      final itemRows = await txn.rawQuery(
        '''
        SELECT i.*
        FROM ${DatabaseTables.cartItems} AS i
        INNER JOIN ${DatabaseTables.cartDrafts} AS d
          ON i.cart_id = d.id
        WHERE d.account_id = ?
        ${status == null ? '' : 'AND d.status = ?'}
        ORDER BY i.cart_id ASC, i.product_key ASC
        ''',
        args,
      );

      final groupedItems = <int, List<CartItemModel>>{};

      for (final row in itemRows) {
        final cartId = row['cart_id'] as int;

        groupedItems
            .putIfAbsent(cartId, () => [])
            .add(CartItemModel.fromMap(row));
      }

      return draftRows.map((row) {
        final cartId = row['id'] as int;

        return CartDraftModel.fromMap(
          row,
          items: groupedItems[cartId] ?? [],
        );
      }).toList();
    });
  }

  // Get a single cart draft.
  Future<CartDraftModel?> getById({
    required int accountId,
    required int cartId,
  }) async {
    _validateAccount(accountId);
    _validateCartId(cartId);

    final db = await _appDatabase.database;

    return db.transaction((txn) {
      return _readDraft(
        txn,
        accountId: accountId,
        cartId: cartId,
      );
    });
  }

  // Create or update a cart draft.
  Future<CartDraftModel> saveDraft({
    required int accountId,
    required CartDraftModel draft,
  }) async {
    _validateAccount(accountId);

    if (draft.accountId != accountId) {
      throw const ApiException(
        type: ApiErrorType.forbidden,
      );
    }

    final issues = CartValidator.validateForSave(draft);

    if (issues.isNotEmpty) {
      throw CartDraftValidationException(issues);
    }

    final db = await _appDatabase.database;

    return db.transaction((txn) async {
      final now = DateTime.now().toUtc();

      final data = draft.copyWith(
        updatedAt: now,
      ).toMap();

      final existingId = draft.id;

      late final int cartId;

      if (existingId == null) {
        // Insert a new draft.
        data.remove('id');

        cartId = await txn.insert(
          DatabaseTables.cartDrafts,
          data,
        );
      } else {
        // Verify account ownership and draft status.
        final existing = await txn.query(
          DatabaseTables.cartDrafts,
          columns: ['id', 'status'],
          where: 'id = ? AND account_id = ?',
          whereArgs: [existingId, accountId],
          limit: 1,
        );

        if (existing.isEmpty) {
          throw const ApiException(
            type: ApiErrorType.notFound,
          );
        }

        if (existing.first['status'] != 'draft') {
          throw CartDraftValidationException([
            CartValidationIssue.alreadyInvoiced,
          ]);
        }

        // Preserve identity and creation date.
        data.remove('id');
        data.remove('account_id');
        data.remove('created_at');
        data.remove('status');

        final updatedRows = await txn.update(
          DatabaseTables.cartDrafts,
          data,
          where:
              'id = ? AND account_id = ? AND status = ?',
          whereArgs: [
            existingId,
            accountId,
            'draft',
          ],
        );

        if (updatedRows != 1) {
          throw StateError(
            'Unable to update cart draft',
          );
        }

        cartId = existingId;

        // Remove old items before saving new items.
        await txn.delete(
          DatabaseTables.cartItems,
          where: 'cart_id = ?',
          whereArgs: [cartId],
        );
      }

      // Save cart items in the same transaction.
      final batch = txn.batch();

      for (final item in draft.items) {
        batch.insert(
          DatabaseTables.cartItems,
          item.toMap(cartId: cartId),
        );
      }

      await batch.commit(noResult: true);

      final savedDraft = await _readDraft(
        txn,
        accountId: accountId,
        cartId: cartId,
      );

      if (savedDraft == null) {
        throw StateError(
          'Unable to retrieve saved cart draft',
        );
      }

      return savedDraft;
    });
  }

  // Delete a cart draft.
  Future<void> deleteDraft({
    required int accountId,
    required int cartId,
  }) async {
    _validateAccount(accountId);
    _validateCartId(cartId);

    final db = await _appDatabase.database;

    await db.transaction((txn) async {
      final rows = await txn.query(
        DatabaseTables.cartDrafts,
        columns: ['id', 'status'],
        where: 'id = ? AND account_id = ?',
        whereArgs: [cartId, accountId],
        limit: 1,
      );

      if (rows.isEmpty) {
        throw const ApiException(
          type: ApiErrorType.notFound,
        );
      }

      if (rows.first['status'] != 'draft') {
        throw CartDraftValidationException([
          CartValidationIssue.alreadyInvoiced,
        ]);
      }

      final deletedRows = await txn.delete(
        DatabaseTables.cartDrafts,
        where:
            'id = ? AND account_id = ? AND status = ?',
        whereArgs: [
          cartId,
          accountId,
          'draft',
        ],
      );

      if (deletedRows != 1) {
        throw StateError(
          'Unable to delete cart draft',
        );
      }
    });
  }

  // Read draft metadata and items.
  Future<CartDraftModel?> _readDraft(
    DatabaseExecutor executor, {
    required int accountId,
    required int cartId,
  }) async {
    final rows = await executor.query(
      DatabaseTables.cartDrafts,
      where: 'id = ? AND account_id = ?',
      whereArgs: [cartId, accountId],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    final itemRows = await executor.query(
      DatabaseTables.cartItems,
      where: 'cart_id = ?',
      whereArgs: [cartId],
      orderBy: 'product_key ASC',
    );

    final items = itemRows
        .map(CartItemModel.fromMap)
        .toList();

    return CartDraftModel.fromMap(
      rows.first,
      items: items,
    );
  }

  void _validateAccount(int accountId) {
    if (accountId <= 0) {
      throw ArgumentError('Invalid account ID');
    }
  }

  void _validateCartId(int cartId) {
    if (cartId <= 0) {
      throw ArgumentError('Invalid cart ID');
    }
  }
}