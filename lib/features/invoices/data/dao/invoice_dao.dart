import 'package:sqflite/sqflite.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/database/database_tables.dart';

import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';

import '../../domain/invoice_generator.dart';

import '../models/invoice_model.dart';
import '../models/invoice_item_model.dart';

enum InvoiceDaoError {
  invalidAccount,
  invalidCart,
  invalidInvoiceId,
  cartNotFound,
  cartChanged,
  alreadyInvoiced,
  invoiceNotFound,
  invalidStatusTransition,
}

class InvoiceDaoException implements Exception {
  final InvoiceDaoError type;

  const InvoiceDaoException(this.type);

  @override
  String toString() {
    return 'InvoiceDaoException(${type.name})';
  }
}

class InvoiceDao {
  final AppDatabase _appDatabase;

  InvoiceDao(this._appDatabase);

  // Account validation

  void _validateAccount(int accountId) {
    if (accountId <= 0) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invalidAccount,
      );
    }
  }

  // Get all invoices

  Future<List<InvoiceModel>> getAll({
    required int accountId,

    InvoiceStatus? status,

    String query = '',

    DateTime? fromInclusive,

    DateTime? toExclusive,
  }) async {
    _validateAccount(accountId);

    if (fromInclusive != null &&
        toExclusive != null &&
        !fromInclusive.isBefore(toExclusive)) {
      throw ArgumentError('Invalid date range');
    }

    final db = await _appDatabase.database;

    final conditions = <String>[
      'inv.account_id = ?',
    ];

    final arguments = <Object?>[
      accountId,
    ];

    // Filter by status

    if (status != null) {
      conditions.add('inv.status = ?');

      arguments.add(status.name);
    }

    // Search by invoice number or customer name

    final search = query.trim();

    if (search.isNotEmpty) {
      conditions.add('''
        (
          instr(lower(inv.invoice_number), lower(?)) > 0
          OR
          instr(lower(inv.customer_name), lower(?)) > 0
        )
      ''');

      arguments.addAll([
        search,
        search,
      ]);
    }

    // Filter by start date

    if (fromInclusive != null) {
      conditions.add(
        'julianday(inv.created_at) >= julianday(?)',
      );

      arguments.add(
        fromInclusive.toUtc().toIso8601String(),
      );
    }

    // Filter by end date

    if (toExclusive != null) {
      conditions.add(
        'julianday(inv.created_at) < julianday(?)',
      );

      arguments.add(
        toExclusive.toUtc().toIso8601String(),
      );
    }

    final where = conditions.join(' AND ');

    return db.transaction<List<InvoiceModel>>(
      (txn) async {
        final invoiceRows = await txn.rawQuery(
          '''
          SELECT inv.*
          FROM ${DatabaseTables.invoices} AS inv
          WHERE $where
          ORDER BY
            julianday(inv.created_at) DESC,
            inv.id DESC
          ''',
          arguments,
        );

        if (invoiceRows.isEmpty) {
          return const <InvoiceModel>[];
        }

        // Load invoice items with a single query

        final itemRows = await txn.rawQuery(
          '''
          SELECT item.*
          FROM ${DatabaseTables.invoiceItems} AS item

          INNER JOIN ${DatabaseTables.invoices} AS inv
            ON item.invoice_id = inv.id

          WHERE $where

          ORDER BY
            item.invoice_id ASC,
            item.product_key ASC
          ''',
          arguments,
        );

        final groupedItems =
            <int, List<InvoiceItemModel>>{};

        for (final row in itemRows) {
          final invoiceId =
              row['invoice_id'] as int;

          groupedItems
              .putIfAbsent(
                invoiceId,
                () => [],
              )
              .add(
                InvoiceItemModel.fromMap(row),
              );
        }

        return List<InvoiceModel>.unmodifiable(
          invoiceRows.map((row) {
            final invoiceId = row['id'] as int;

            return InvoiceModel.fromMap(
              row,

              items: groupedItems[invoiceId] ?? [],
            );
          }),
        );
      },
    );
  }

  // Get invoice by ID

  Future<InvoiceModel?> getById({
    required int accountId,
    required int invoiceId,
  }) async {
    _validateAccount(accountId);

    if (invoiceId <= 0) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invalidInvoiceId,
      );
    }

    final db = await _appDatabase.database;

    return db.transaction(
      (txn) => _readInvoice(
        txn,

        where: 'account_id = ? AND id = ?',

        whereArgs: [
          accountId,
          invoiceId,
        ],
      ),
    );
  }

  // Get invoice by source cart ID

  Future<InvoiceModel?> getBySourceCartId({
    required int accountId,
    required int sourceCartId,
  }) async {
    _validateAccount(accountId);

    if (sourceCartId <= 0) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invalidCart,
      );
    }

    final db = await _appDatabase.database;

    return db.transaction(
      (txn) => _readInvoice(
        txn,

        where:
            'account_id = ? AND source_cart_id = ?',

        whereArgs: [
          accountId,
          sourceCartId,
        ],
      ),
    );
  }

  // Read one invoice and its items

  Future<InvoiceModel?> _readInvoice(
    DatabaseExecutor executor, {
    required String where,
    required List<Object?> whereArgs,
  }) async {
    final invoiceRows = await executor.query(
      DatabaseTables.invoices,

      where: where,

      whereArgs: whereArgs,

      limit: 1,
    );

    if (invoiceRows.isEmpty) {
      return null;
    }

    final invoiceRow = invoiceRows.first;

    final invoiceId = invoiceRow['id'] as int;

    final itemRows = await executor.query(
      DatabaseTables.invoiceItems,

      where: 'invoice_id = ?',

      whereArgs: [
        invoiceId,
      ],

      orderBy: 'product_key ASC',
    );

    final items = itemRows
        .map(InvoiceItemModel.fromMap)
        .toList();

    return InvoiceModel.fromMap(
      invoiceRow,

      items: items,
    );
  }

  // Create invoice from saved local cart

  Future<InvoiceModel> createFromCart({
    required int accountId,

    required CartDraftModel expectedDraft,

    required Map<String, int> availableStock,

    Map<String, Object?> customerSnapshot = const {},
  }) async {
    _validateAccount(accountId);

    final cartId = expectedDraft.id;

    if (cartId == null ||
        cartId <= 0 ||
        expectedDraft.accountId != accountId) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invalidCart,
      );
    }

    final stock =
        Map<String, int>.unmodifiable(availableStock);

    final snapshot =
        Map<String, Object?>.unmodifiable(
      customerSnapshot,
    );

    final db = await _appDatabase.database;

    return db.transaction<InvoiceModel>(
      (txn) async {
        // Read current saved cart

        final currentDraft = await _readCart(
          txn,

          accountId: accountId,

          cartId: cartId,
        );

        if (currentDraft == null) {
          throw const InvoiceDaoException(
            InvoiceDaoError.cartNotFound,
          );
        }

        // Prevent duplicate invoice

        final existingInvoices = await txn.query(
          DatabaseTables.invoices,

          columns: ['id'],

          where:
              'account_id = ? AND source_cart_id = ?',

          whereArgs: [
            accountId,
            cartId,
          ],

          limit: 1,
        );

        if (existingInvoices.isNotEmpty ||
            currentDraft.isInvoiced) {
          throw const InvoiceDaoException(
            InvoiceDaoError.alreadyInvoiced,
          );
        }

        // Ensure cart has not changed after stock check

        if (!_sameDraft(
          expectedDraft,
          currentDraft,
        )) {
          throw const InvoiceDaoException(
            InvoiceDaoError.cartChanged,
          );
        }

        // Generate invoice from current saved cart

        final invoice = InvoiceGenerator.generate(
          draft: currentDraft,

          availableStock: stock,

          customerSnapshot: snapshot,
        );

        // Insert invoice

        final invoiceId = await txn.insert(
          DatabaseTables.invoices,

          invoice.toMap(),

          conflictAlgorithm: ConflictAlgorithm.abort,
        );

        // Insert invoice items

        final batch = txn.batch();

        for (final item in invoice.items) {
          batch.insert(
            DatabaseTables.invoiceItems,

            item.toMap(
              invoiceId: invoiceId,
            ),

            conflictAlgorithm:
                ConflictAlgorithm.abort,
          );
        }

        await batch.commit(
          noResult: true,
        );

        // Mark source cart as invoiced

        final updatedRows = await txn.update(
          DatabaseTables.cartDrafts,

          {
            'status':
                CartDraftStatus.invoiced.name,

            'updated_at':
                invoice.createdAt.toIso8601String(),
          },

          where: '''
            id = ?
            AND account_id = ?
            AND status = ?
          ''',

          whereArgs: [
            cartId,
            accountId,
            CartDraftStatus.draft.name,
          ],
        );

        if (updatedRows != 1) {
          throw const InvoiceDaoException(
            InvoiceDaoError.cartChanged,
          );
        }

        return invoice.copyWith(
          id: invoiceId,
        );
      },
    );
  }

  // Read cart within the same transaction

  Future<CartDraftModel?> _readCart(
    DatabaseExecutor executor, {
    required int accountId,
    required int cartId,
  }) async {
    final cartRows = await executor.query(
      DatabaseTables.cartDrafts,

      where: 'id = ? AND account_id = ?',

      whereArgs: [
        cartId,
        accountId,
      ],

      limit: 1,
    );

    if (cartRows.isEmpty) {
      return null;
    }

    final itemRows = await executor.query(
      DatabaseTables.cartItems,

      where: 'cart_id = ?',

      whereArgs: [
        cartId,
      ],

      orderBy: 'product_key ASC',
    );

    final items = itemRows
        .map(CartItemModel.fromMap)
        .toList();

    return CartDraftModel.fromMap(
      cartRows.first,

      items: items,
    );
  }

  // Compare cart contents before saving invoice

  bool _sameDraft(
    CartDraftModel expected,
    CartDraftModel current,
  ) {
    if (expected.id != current.id ||
        expected.accountId != current.accountId ||
        expected.customerKey != current.customerKey ||
        expected.customerName != current.customerName ||
        expected.currencyCode != current.currencyCode ||
        expected.status != current.status ||
        expected.discount.type != current.discount.type ||
        expected.discount.value != current.discount.value ||
        expected.items.length != current.items.length ||
        !expected.updatedAt.isAtSameMomentAs(
          current.updatedAt,
        )) {
      return false;
    }

    final currentItems = <String, CartItemModel>{
      for (final item in current.items)
        item.productKey: item,
    };

    if (currentItems.length != current.items.length) {
      return false;
    }

    final expectedKeys = <String>{};

    for (final expectedItem in expected.items) {
      if (!expectedKeys.add(
        expectedItem.productKey,
      )) {
        return false;
      }

      final currentItem =
          currentItems[expectedItem.productKey];

      if (currentItem == null ||
          expectedItem.productName !=
              currentItem.productName ||
          expectedItem.unitPriceMinor !=
              currentItem.unitPriceMinor ||
          expectedItem.quantity !=
              currentItem.quantity) {
        return false;
      }
    }

    return true;
  }

  // Change invoice status

  Future<InvoiceModel> changeStatus({
    required int accountId,

    required int invoiceId,

    required InvoiceStatus status,
  }) async {
    _validateAccount(accountId);

    if (invoiceId <= 0) {
      throw const InvoiceDaoException(
        InvoiceDaoError.invalidInvoiceId,
      );
    }

    final db = await _appDatabase.database;

    return db.transaction<InvoiceModel>(
      (txn) async {
        final invoice = await _readInvoice(
          txn,

          where: 'id = ? AND account_id = ?',

          whereArgs: [
            invoiceId,
            accountId,
          ],
        );

        if (invoice == null) {
          throw const InvoiceDaoException(
            InvoiceDaoError.invoiceNotFound,
          );
        }

        // Idempotent update

        if (invoice.status == status) {
          return invoice;
        }

        // Validate new status

        final allowed = InvoiceGenerator.canTransition(
          from: invoice.status,

          to: status,
        );

        if (!allowed) {
          throw const InvoiceDaoException(
            InvoiceDaoError.invalidStatusTransition,
          );
        }

        final updatedRows = await txn.update(
          DatabaseTables.invoices,

          {
            'status': status.name,
          },

          where: '''
            id = ?
            AND account_id = ?
            AND status = ?
          ''',

          whereArgs: [
            invoiceId,
            accountId,
            invoice.status.name,
          ],
        );

        if (updatedRows != 1) {
          throw const InvoiceDaoException(
            InvoiceDaoError.invalidStatusTransition,
          );
        }

        return invoice.copyWith(
          status: status,
        );
      },
    );
  }

  // Approve invoice

  Future<InvoiceModel> approveInvoice({
    required int accountId,
    required int invoiceId,
  }) {
    return changeStatus(
      accountId: accountId,
      invoiceId: invoiceId,
      status: InvoiceStatus.approved,
    );
  }

  // Cancel invoice

  Future<InvoiceModel> cancelInvoice({
    required int accountId,
    required int invoiceId,
  }) {
    return changeStatus(
      accountId: accountId,
      invoiceId: invoiceId,
      status: InvoiceStatus.cancelled,
    );
  }
}