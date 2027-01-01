import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/database/database_tables.dart';
import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/carts/data/dao/cart_draft_dao.dart';

import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';

import 'package:store/features/carts/domain/cart_validator.dart';

void main() {
  late AppDatabase database;
  late CartDraftDao dao;

  const accountId = 1;

  final createdAt = DateTime.utc(2026, 1, 1);

  final phone = CartItemModel(
    productKey: 'remote:1',
    productName: 'Phone',
    unitPriceMinor: 50000,
    quantity: 2,
  );

  final laptop = CartItemModel(
    productKey: 'remote:2',
    productName: 'Laptop',
    unitPriceMinor: 100000,
    quantity: 1,
  );

  final charger = CartItemModel(
    productKey: 'local:charger',
    productName: 'Charger',
    unitPriceMinor: 2500,
    quantity: 3,
  );

  CartDraftModel createDraft({
    int ownerId = accountId,
    List<CartItemModel>? items,
    DiscountModel discount = const DiscountModel.none(),
  }) {
    return CartDraftModel(
      accountId: ownerId,
      customerKey: 'remote:1',
      customerName: 'Test Customer',
      currencyCode: 'USD',
      discount: discount,
      items: items ?? [phone, laptop],
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  Matcher apiError(ApiErrorType type) {
    return isA<ApiException>().having(
      (error) => error.type,
      'type',
      type,
    );
  }

  Matcher validationIssue(CartValidationIssue issue) {
    return isA<CartDraftValidationException>().having(
      (error) => error.issues,
      'issues',
      contains(issue),
    );
  }

  Future<void> markInvoiced(int cartId) async {
    final db = await database.database;

    await db.update(
      DatabaseTables.cartDrafts,
      {'status': 'invoiced'},
      where: 'id = ? AND account_id = ?',
      whereArgs: [cartId, accountId],
    );
  }

  Future<void> createFailingTrigger() async {
    final db = await database.database;

    await db.execute(
      '''
      CREATE TRIGGER test_cart_item_failure
      BEFORE INSERT ON ${DatabaseTables.cartItems}
      WHEN NEW.product_key = 'remote:2'
      BEGIN
        SELECT RAISE(ABORT, 'Forced test failure');
      END
      ''',
    );
  }

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );

    await database.initialize();

    dao = CartDraftDao(database);
  });

  tearDown(() async {
    await database.close();
  });

  group('CartDraftDao - Saving and loading', () {
    // 1. Empty database.

    test('returns empty list when no carts exist', () async {
      final result = await dao.getAll(
        accountId: accountId,
      );

      expect(result, isEmpty);
    });

    // 2. Save new cart and items.

    test('saves cart draft with generated ID and items', () async {
      final saved = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      expect(saved.id, isNotNull);
      expect(saved.id, greaterThan(0));
      expect(saved.accountId, accountId);
      expect(saved.isNew, isFalse);
      expect(saved.isInvoiced, isFalse);
      expect(saved.customerName, 'Test Customer');
      expect(saved.currencyCode, 'USD');

      expect(
        saved.items,
        [phone, laptop],
      );

      final restored = await dao.getById(
        accountId: accountId,
        cartId: saved.id!,
      );

      expect(restored, saved);
    });

    // 3. Unique cart identities.

    test('generates unique IDs for new drafts', () async {
      final first = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      final second = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      expect(first.id, isNot(second.id));

      final drafts = await dao.getAll(
        accountId: accountId,
      );

      expect(drafts, hasLength(2));
    });

    // 4. Preserve identity and creation date.

    test('preserves cart ID and creation date during update', () async {
      final saved = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      final updated = await dao.saveDraft(
        accountId: accountId,
        draft: CartDraftModel(
          id: saved.id,
          accountId: accountId,
          customerKey: 'remote:2',
          customerName: 'Updated Customer',
          items: saved.items,
          createdAt: DateTime.utc(2026, 6, 1),
          updatedAt: DateTime.utc(2026, 6, 1),
        ),
      );

      expect(updated.id, saved.id);
      expect(updated.createdAt, saved.createdAt);
      expect(updated.customerKey, 'remote:2');

      expect(
        updated.customerName,
        'Updated Customer',
      );

      expect(
        updated.updatedAt.isBefore(saved.updatedAt),
        isFalse,
      );
    });

    // 5. Replace existing items.

    test('replaces old cart items when updating draft', () async {
      final saved = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      final updatedPhone = phone.copyWith(
        quantity: 5,
      );

      final updated = await dao.saveDraft(
        accountId: accountId,
        draft: saved.copyWith(
          items: [updatedPhone, charger],
        ),
      );

      expect(updated.items, hasLength(2));

      expect(
        updated.items,
        unorderedEquals([
          updatedPhone,
          charger,
        ]),
      );

      expect(
        updated.items.any(
          (item) => item.productKey == laptop.productKey,
        ),
        isFalse,
      );

      final db = await database.database;

      final rows = await db.query(
        DatabaseTables.cartItems,
        where: 'cart_id = ?',
        whereArgs: [updated.id],
      );

      expect(rows, hasLength(2));
    });

    // 6. Save and restore discount.

    test('preserves fixed and percentage discounts', () async {
      final fixedDraft = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(
          discount: DiscountModel.fixed(5000),
        ),
      );

      expect(
        fixedDraft.discount.type,
        DiscountType.fixed,
      );

      expect(fixedDraft.discount.value, 5000);

      final percentageDraft = await dao.saveDraft(
        accountId: accountId,
        draft: fixedDraft.copyWith(
          discount: DiscountModel.percentage(1250),
        ),
      );

      expect(
        percentageDraft.discount.type,
        DiscountType.percentage,
      );

      expect(
        percentageDraft.discount.value,
        1250,
      );

      final restored = await dao.getById(
        accountId: accountId,
        cartId: percentageDraft.id!,
      );

      expect(restored?.discount, percentageDraft.discount);
    });

    // 7. Filter drafts by status.

    test('filters carts by draft and invoiced status', () async {
      final draft = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      final invoiced = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(items: [charger]),
      );

      await markInvoiced(invoiced.id!);

      final drafts = await dao.getAll(
        accountId: accountId,
        status: CartDraftStatus.draft,
      );

      final invoicedCarts = await dao.getAll(
        accountId: accountId,
        status: CartDraftStatus.invoiced,
      );

      expect(drafts, hasLength(1));
      expect(drafts.single.id, draft.id);

      expect(invoicedCarts, hasLength(1));
      expect(invoicedCarts.single.id, invoiced.id);

      expect(
        invoicedCarts.single.isInvoiced,
        isTrue,
      );

      expect(
        invoicedCarts.single.items,
        [charger],
      );
    });
  });

  group('CartDraftDao - Account isolation', () {
    // 8. Isolate accounts.

    test('isolates carts and items between accounts', () async {
      final first = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      final second = await dao.saveDraft(
        accountId: 2,
        draft: createDraft(
          ownerId: 2,
          items: [charger],
        ),
      );

      final firstAccount = await dao.getAll(
        accountId: accountId,
      );

      final secondAccount = await dao.getAll(
        accountId: 2,
      );

      expect(firstAccount, [first]);
      expect(secondAccount, [second]);

      expect(
        await dao.getById(
          accountId: accountId,
          cartId: second.id!,
        ),
        isNull,
      );
    });

    // 9. Reject mismatched draft account.

    test('rejects saving draft for different account', () async {
      await expectLater(
        dao.saveDraft(
          accountId: accountId,
          draft: createDraft(ownerId: 2),
        ),
        throwsA(
          apiError(ApiErrorType.forbidden),
        ),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });

    // 10. Prevent cross-account update.

    test('prevents updating another account cart', () async {
      final saved = await dao.saveDraft(
        accountId: 2,
        draft: createDraft(ownerId: 2),
      );

      final invalidUpdate = createDraft().copyWith(
        id: saved.id,
        customerName: 'Unauthorized update',
      );

      await expectLater(
        dao.saveDraft(
          accountId: accountId,
          draft: invalidUpdate,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );

      final original = await dao.getById(
        accountId: 2,
        cartId: saved.id!,
      );

      expect(original, saved);
    });

    // 11. Prevent cross-account deletion.

    test('prevents deleting another account cart', () async {
      final saved = await dao.saveDraft(
        accountId: 2,
        draft: createDraft(ownerId: 2),
      );

      await expectLater(
        dao.deleteDraft(
          accountId: accountId,
          cartId: saved.id!,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );

      expect(
        await dao.getById(
          accountId: 2,
          cartId: saved.id!,
        ),
        saved,
      );
    });
  });

  group('CartDraftDao - Validation', () {
    // 12. Invalid account IDs.

    test('rejects invalid account IDs', () async {
      for (final invalidId in [0, -1]) {
        await expectLater(
          dao.getAll(accountId: invalidId),
          throwsA(isA<ArgumentError>()),
        );
      }
    });

    // 13. Invalid cart IDs.

    test('rejects invalid cart IDs', () async {
      for (final invalidId in [0, -1]) {
        await expectLater(
          dao.getById(
            accountId: accountId,
            cartId: invalidId,
          ),
          throwsA(isA<ArgumentError>()),
        );

        await expectLater(
          dao.deleteDraft(
            accountId: accountId,
            cartId: invalidId,
          ),
          throwsA(isA<ArgumentError>()),
        );
      }
    });

    // 14. Missing cart.

    test('returns null for nonexistent cart', () async {
      final result = await dao.getById(
        accountId: accountId,
        cartId: 999,
      );

      expect(result, isNull);
    });

    // 15. Delete missing cart.

    test('throws notFound when deleting nonexistent cart', () async {
      await expectLater(
        dao.deleteDraft(
          accountId: accountId,
          cartId: 999,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );
    });

    // 16. Empty draft validation.

    test('rejects drafts without cart items', () async {
      final draft = createDraft(
        items: [],
      );

      await expectLater(
        dao.saveDraft(
          accountId: accountId,
          draft: draft,
        ),
        throwsA(
          validationIssue(
            CartValidationIssue.itemsRequired,
          ),
        ),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });

    // 17. Prevent invoiced cart update.

    test('prevents updating cart already invoiced in database', () async {
      final saved = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      await markInvoiced(saved.id!);

      final staleDraft = saved.copyWith(
        customerName: 'Invalid update',
      );

      await expectLater(
        dao.saveDraft(
          accountId: accountId,
          draft: staleDraft,
        ),
        throwsA(
          validationIssue(
            CartValidationIssue.alreadyInvoiced,
          ),
        ),
      );

      final restored = await dao.getById(
        accountId: accountId,
        cartId: saved.id!,
      );

      expect(restored?.isInvoiced, isTrue);

      expect(
        restored?.customerName,
        saved.customerName,
      );
    });

    // 18. Prevent invoiced cart deletion.

    test('prevents deleting invoiced cart', () async {
      final saved = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      await markInvoiced(saved.id!);

      await expectLater(
        dao.deleteDraft(
          accountId: accountId,
          cartId: saved.id!,
        ),
        throwsA(
          validationIssue(
            CartValidationIssue.alreadyInvoiced,
          ),
        ),
      );

      final restored = await dao.getById(
        accountId: accountId,
        cartId: saved.id!,
      );

      expect(restored?.isInvoiced, isTrue);
      expect(restored?.items, saved.items);
    });
  });

  group('CartDraftDao - Transactions', () {
    // 19. Cascade deletion.

    test('deletes cart items when draft is deleted', () async {
      final saved = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(),
      );

      await dao.deleteDraft(
        accountId: accountId,
        cartId: saved.id!,
      );

      final restored = await dao.getById(
        accountId: accountId,
        cartId: saved.id!,
      );

      expect(restored, isNull);

      final db = await database.database;

      final rows = await db.query(
        DatabaseTables.cartItems,
        where: 'cart_id = ?',
        whereArgs: [saved.id],
      );

      expect(rows, isEmpty);
    });

    // 20. Rollback failed new draft insertion.

    test('rolls back new draft when item insertion fails', () async {
      await createFailingTrigger();

      await expectLater(
        dao.saveDraft(
          accountId: accountId,
          draft: createDraft(),
        ),
        throwsA(isA<DatabaseException>()),
      );

      final db = await database.database;

      final drafts = await db.query(
        DatabaseTables.cartDrafts,
      );

      final items = await db.query(
        DatabaseTables.cartItems,
      );

      expect(drafts, isEmpty);
      expect(items, isEmpty);
    });

    // 21. Rollback failed existing draft update.

    test('restores original cart when update transaction fails', () async {
      final original = await dao.saveDraft(
        accountId: accountId,
        draft: createDraft(
          items: [phone],
        ),
      );

      await createFailingTrigger();

      final invalidUpdate = original.copyWith(
        customerName: 'Changed Customer',
        items: [
          phone.copyWith(quantity: 10),
          laptop,
        ],
      );

      await expectLater(
        dao.saveDraft(
          accountId: accountId,
          draft: invalidUpdate,
        ),
        throwsA(isA<DatabaseException>()),
      );

      final restored = await dao.getById(
        accountId: accountId,
        cartId: original.id!,
      );

      expect(restored, original);
      expect(restored?.items, [phone]);

      expect(
        restored?.customerName,
        original.customerName,
      );
    });
  });
}