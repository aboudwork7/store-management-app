import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:sqflite/sqflite.dart'
    show DatabaseException, inMemoryDatabasePath;

import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show sqfliteFfiInit, databaseFactoryFfi;

import 'package:store/core/database/app_database.dart';
import 'package:store/core/database/database_tables.dart';

import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';

import 'package:store/features/invoices/data/dao/invoice_dao.dart';
import 'package:store/features/invoices/data/models/invoice_model.dart';
import 'package:store/features/invoices/data/repositories/invoices_repository.dart';
import 'package:store/features/invoices/domain/invoice_generator.dart';

class MockCartsRepository extends Mock
    implements CartsRepository {}

Matcher daoError(InvoiceDaoError type) {
  return isA<InvoiceDaoException>().having(
    (error) => error.type,
    'type',
    type,
  );
}

void main() {
  late AppDatabase database;

  late InvoiceDao invoiceDao;

  const stock = {
    'remote:1': 10,
  };

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    database = AppDatabase(
      factory: databaseFactoryFfi,

      databasePath: inMemoryDatabasePath,
    );

    await database.initialize();

    invoiceDao = InvoiceDao(database);
  });

  tearDown(() async {
    await database.close();
  });

  // Insert a test cart into the isolated database.

  Future<CartDraftModel> createSavedCart({
    int accountId = 1,
  }) async {
    final date = DateTime.utc(2026, 12, 24);

    final draft = CartDraftModel(
      accountId: accountId,

      customerKey: 'remote:10',

      customerName: 'Test customer',

      discount: DiscountModel.percentage(1000),

      createdAt: date,

      updatedAt: date,

      items: [
        CartItemModel(
          productKey: 'remote:1',

          productName: 'Test product',

          unitPriceMinor: 1500,

          quantity: 2,
        ),
      ],
    );

    final db = await database.database;

    return db.transaction<CartDraftModel>(
      (txn) async {
        final cartId = await txn.insert(
          DatabaseTables.cartDrafts,

          draft.toMap(),
        );

        for (final item in draft.items) {
          await txn.insert(
            DatabaseTables.cartItems,

            item.toMap(
              cartId: cartId,
            ),
          );
        }

        return draft.copyWith(
          id: cartId,
        );
      },
    );
  }

  // Create an invoice from a saved test cart.

  Future<InvoiceModel> createInvoice(
    CartDraftModel draft,
  ) {
    return invoiceDao.createFromCart(
      accountId: draft.accountId,

      expectedDraft: draft,

      availableStock: stock,

      customerSnapshot: {
        'email': 'test@example.com',
      },
    );
  }

  // Read the current status of a saved cart.

  Future<String> readCartStatus(
    int cartId,
  ) async {
    final db = await database.database;

    final rows = await db.query(
      DatabaseTables.cartDrafts,

      columns: ['status'],

      where: 'id = ?',

      whereArgs: [cartId],
    );

    return rows.single['status'] as String;
  }

  group('InvoiceDao database tests', () {
    // Test 1: Successful persistence.

    test('saves invoice items and updates cart status', () async {
      final draft = await createSavedCart();

      final invoice = await createInvoice(draft);

      expect(invoice.id, isNotNull);

      expect(invoice.accountId, 1);

      expect(invoice.sourceCartId, draft.id);

      expect(invoice.subtotalMinor, 3000);

      expect(invoice.discountMinor, 300);

      expect(invoice.totalMinor, 2700);

      expect(invoice.items.length, 1);

      expect(invoice.items.single.quantity, 2);

      expect(
        invoice.items.single.unitPriceMinor,
        1500,
      );

      final restored =
          await invoiceDao.getById(
        accountId: 1,

        invoiceId: invoice.id!,
      );

      expect(restored, invoice);

      expect(
        await readCartStatus(draft.id!),
        CartDraftStatus.invoiced.name,
      );
    });

    // Test 2: Duplicate invoice prevention.

    test('rejects duplicate invoices for the same cart', () async {
      final draft = await createSavedCart();

      await createInvoice(draft);

      await expectLater(
        createInvoice(draft),

        throwsA(
          daoError(
            InvoiceDaoError.alreadyInvoiced,
          ),
        ),
      );

      final invoices = await invoiceDao.getAll(
        accountId: 1,
      );

      expect(invoices.length, 1);
    });

    // Test 3: Concurrent invoice creation.

    test('allows only one concurrent invoice per cart', () async {
      final draft = await createSavedCart();

      Future<Object> attemptCreation() async {
        try {
          return await createInvoice(draft);
        } on InvoiceDaoException catch (error) {
          return error;
        }
      }

      final results = await Future.wait<Object>([
        attemptCreation(),
        attemptCreation(),
      ]);

      final successfulInvoices =
          results.whereType<InvoiceModel>().toList();

      final failures =
          results.whereType<InvoiceDaoException>().toList();

      expect(successfulInvoices.length, 1);

      expect(failures.length, 1);

      expect(
        failures.single.type,
        InvoiceDaoError.alreadyInvoiced,
      );

      final invoices = await invoiceDao.getAll(
        accountId: 1,
      );

      expect(invoices.length, 1);
    });

    // Test 4: Missing stock verification.

    test('rejects invoice when stock is not verified', () async {
      final draft = await createSavedCart();

      await expectLater(
        invoiceDao.createFromCart(
          accountId: 1,

          expectedDraft: draft,

          availableStock: {},
        ),

        throwsA(
          isA<InvoiceGenerationException>().having(
            (error) => error.type,

            'type',

            InvoiceGenerationError.stockNotVerified,
          ),
        ),
      );

      expect(
        await invoiceDao.getAll(accountId: 1),
        isEmpty,
      );

      expect(
        await readCartStatus(draft.id!),
        CartDraftStatus.draft.name,
      );
    });

    // Test 5: Transaction rollback.

    test('rolls back invoice and items when cart update fails', () async {
      final draft = await createSavedCart();

      final db = await database.database;

      // Force an error after invoice insertion.
      // This trigger exists only in the test database.

      await db.execute('''
        CREATE TRIGGER test_invoice_rollback
        BEFORE UPDATE OF status
        ON ${DatabaseTables.cartDrafts}
        WHEN NEW.status = 'invoiced'
        BEGIN
          SELECT RAISE(
            ABORT,
            'Simulated cart update failure'
          );
        END
      ''');

      await expectLater(
        createInvoice(draft),

        throwsA(
          isA<DatabaseException>(),
        ),
      );

      final invoiceRows = await db.query(
        DatabaseTables.invoices,
      );

      final itemRows = await db.query(
        DatabaseTables.invoiceItems,
      );

      expect(invoiceRows, isEmpty);

      expect(itemRows, isEmpty);

      expect(
        await readCartStatus(draft.id!),
        CartDraftStatus.draft.name,
      );
    });

    // Test 6: Cart changed after stock verification.

    test('rejects invoice if saved cart contents changed', () async {
      final draft = await createSavedCart();

      final db = await database.database;

      await db.update(
        DatabaseTables.cartItems,

        {
          'quantity': 3,
        },

        where: 'cart_id = ? AND product_key = ?',

        whereArgs: [
          draft.id,

          'remote:1',
        ],
      );

      await expectLater(
        createInvoice(draft),

        throwsA(
          daoError(
            InvoiceDaoError.cartChanged,
          ),
        ),
      );

      expect(
        await invoiceDao.getAll(accountId: 1),
        isEmpty,
      );

      expect(
        await readCartStatus(draft.id!),
        CartDraftStatus.draft.name,
      );
    });

    // Test 7: Account separation.

    test('prevents access to invoices of another account', () async {
      final draft = await createSavedCart(
        accountId: 1,
      );

      final invoice = await createInvoice(draft);

      final anotherCartsRepository =
          MockCartsRepository();

      when(
        () => anotherCartsRepository.accountId,
      ).thenReturn(2);

      final anotherRepository =
          InvoicesRepository(
        invoiceDao,

        anotherCartsRepository,

        accountId: 2,
      );

      expect(
        await anotherRepository.getInvoices(),
        isEmpty,
      );

      await expectLater(
        anotherRepository.getInvoiceById(
          invoice.id!,
        ),

        throwsA(
          daoError(
            InvoiceDaoError.invoiceNotFound,
          ),
        ),
      );

      await expectLater(
        anotherRepository.approveInvoice(
          invoice.id!,
        ),

        throwsA(
          daoError(
            InvoiceDaoError.invoiceNotFound,
          ),
        ),
      );
    });

    // Test 8: Invoice status transitions.

    test('validates invoice status changes in database', () async {
      final draft = await createSavedCart();

      final invoice = await createInvoice(draft);

      final approved =
          await invoiceDao.approveInvoice(
        accountId: 1,

        invoiceId: invoice.id!,
      );

      expect(
        approved.status,
        InvoiceStatus.approved,
      );

      final cancelled =
          await invoiceDao.cancelInvoice(
        accountId: 1,

        invoiceId: invoice.id!,
      );

      expect(
        cancelled.status,
        InvoiceStatus.cancelled,
      );

      await expectLater(
        invoiceDao.approveInvoice(
          accountId: 1,

          invoiceId: invoice.id!,
        ),

        throwsA(
          daoError(
            InvoiceDaoError.invalidStatusTransition,
          ),
        ),
      );

      final restored =
          await invoiceDao.getById(
        accountId: 1,

        invoiceId: invoice.id!,
      );

      expect(
        restored?.status,
        InvoiceStatus.cancelled,
      );
    });

    // Test 9: Repository duplicate protection.

    test('repository rejects duplicate before loading cart', () async {
      final draft = await createSavedCart();

      await createInvoice(draft);

      final cartsRepository =
          MockCartsRepository();

      when(
        () => cartsRepository.accountId,
      ).thenReturn(1);

      final repository =
          InvoicesRepository(
        invoiceDao,

        cartsRepository,

        accountId: 1,
      );

      await expectLater(
        repository.createInvoiceFromCart(
          draft.id!,
        ),

        throwsA(
          daoError(
            InvoiceDaoError.alreadyInvoiced,
          ),
        ),
      );

      verifyNever(
        () => cartsRepository.getDraftById(
          draft.id!,
        ),
      );

      expect(
        (await repository.getInvoices()).length,
        1,
      );
    });
  });
}