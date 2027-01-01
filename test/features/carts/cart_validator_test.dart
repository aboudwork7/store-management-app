import 'package:flutter_test/flutter_test.dart';

import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';

import 'package:store/features/carts/domain/cart_validator.dart';

CartItemModel createItem({
  String productKey = 'remote:1',
  int unitPriceMinor = 1000,
  int quantity = 2,
}) {
  return CartItemModel(
    productKey: productKey,
    productName: 'Test product',
    unitPriceMinor: unitPriceMinor,
    quantity: quantity,
  );
}

CartDraftModel createCart({
  int? id = 1,
  int accountId = 1,
  String customerKey = 'remote:2',
  String customerName = 'Test customer',
  String currencyCode = 'USD',
  DiscountModel discount = const DiscountModel.none(),
  CartDraftStatus status = CartDraftStatus.draft,
  List<CartItemModel>? items,
}) {
  final date = DateTime.utc(2026, 12, 24);

  return CartDraftModel(
    id: id,
    accountId: accountId,
    customerKey: customerKey,
    customerName: customerName,
    currencyCode: currencyCode,
    discount: discount,
    status: status,
    items: items ?? [createItem()],
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  group('CartValidator', () {
    // Test 1: Valid unsaved draft.

    test('allows saving a valid new draft', () {
      final cart = createCart(
        id: null,
      );

      expect(
        CartValidator.validateForSave(cart),
        isEmpty,
      );

      expect(
        CartValidator.canSave(cart),
        isTrue,
      );
    });

    // Test 2: Valid invoice source.

    test('allows invoice creation from a valid saved draft', () {
      final cart = createCart();

      expect(
        CartValidator.validateForInvoice(
          cart,

          availableStock: {
            'remote:1': 2,
          },
        ),
        isEmpty,
      );

      expect(
        CartValidator.canCreateInvoice(cart),
        isTrue,
      );
    });

    // Test 3: Unsaved draft.

    test('rejects invoice creation from unsaved draft', () {
      final cart = createCart(
        id: null,
      );

      final issues =
          CartValidator.validateForInvoice(cart);

      expect(
        issues,

        contains(
          CartValidationIssue.draftMustBeSaved,
        ),
      );

      expect(
        CartValidator.canCreateInvoice(cart),
        isFalse,
      );
    });

    // Test 4: Empty cart.

    test('rejects an empty cart', () {
      final cart = createCart(
        items: [],
      );

      final issues =
          CartValidator.validateForSave(cart);

      expect(
        issues,

        contains(
          CartValidationIssue.itemsRequired,
        ),
      );

      expect(
        CartValidator.canSave(cart),
        isFalse,
      );

      expect(
        CartValidator.canCreateInvoice(cart),
        isFalse,
      );
    });

    // Test 5: Customer is required.

    test('rejects cart without a valid customer', () {
      final missingKey = createCart(
        customerKey: '',
      );

      final missingName = createCart(
        customerName: '',
      );

      final invalidKey = createCart(
        customerKey: 'remote:0',
      );

      for (final cart in [
        missingKey,
        missingName,
        invalidKey,
      ]) {
        expect(
          CartValidator.validateForSave(cart),

          contains(
            CartValidationIssue.customerRequired,
          ),
        );
      }
    });

    // Test 6: Account ownership.

    test('rejects invalid account ID', () {
      final cart = createCart(
        accountId: 0,
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.invalidAccount,
        ),
      );
    });

    // Test 7: Invalid draft identifier.

    test('rejects an invalid draft ID', () {
      final cart = createCart(
        id: -1,
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.invalidDraftId,
        ),
      );

      expect(
        CartValidator.validateForInvoice(cart),

        containsAll([
          CartValidationIssue.invalidDraftId,
          CartValidationIssue.draftMustBeSaved,
        ]),
      );
    });

    // Test 8: Unsupported currency.

    test('rejects unsupported currencies', () {
      final cart = createCart(
        currencyCode: 'EUR',
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.invalidCurrency,
        ),
      );
    });

    // Test 9: Invalid product record key.

    test('rejects invalid product keys', () {
      final cart = createCart(
        items: [
          createItem(
            productKey: 'remote:01',
          ),
        ],
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.invalidProductKey,
        ),
      );
    });

    // Test 10: Local customer and product.

    test('accepts valid local customer and product keys', () {
      final cart = createCart(
        customerKey: 'local:customer123',

        items: [
          createItem(
            productKey: 'local:product123',
          ),
        ],
      );

      expect(
        CartValidator.validateForSave(cart),
        isEmpty,
      );
    });

    // Test 11: Duplicate products.

    test('rejects duplicate product records', () {
      final cart = createCart(
        items: [
          createItem(
            productKey: 'remote:1',
          ),

          createItem(
            productKey: 'remote:1',
          ),
        ],
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.duplicateProduct,
        ),
      );
    });

    // Test 12: Insufficient stock.

    test('rejects quantity above available stock', () {
      final cart = createCart(
        items: [
          createItem(
            quantity: 5,
          ),
        ],
      );

      final issues =
          CartValidator.validateForSave(
        cart,

        availableStock: {
          'remote:1': 3,
        },
      );

      expect(
        issues,

        contains(
          CartValidationIssue.insufficientStock,
        ),
      );

      expect(
        CartValidator.canSave(
          cart,

          availableStock: {
            'remote:1': 0,
          },
        ),
        isFalse,
      );
    });

    // Test 13: Invalid fixed discount.

    test('rejects discount greater than subtotal', () {
      final cart = createCart(
        items: [
          createItem(
            unitPriceMinor: 1000,
            quantity: 1,
          ),
        ],

        discount: DiscountModel.fixed(1500),
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.invalidDiscount,
        ),
      );
    });

    // Test 14: Monetary overflow.

    test('rejects cart totals above the safe maximum', () {
      final cart = createCart(
        items: [
          createItem(
            productKey: 'remote:1',

            unitPriceMinor:
                CartItemModel.maxMinorAmount,

            quantity: 1,
          ),

          createItem(
            productKey: 'remote:2',
            unitPriceMinor: 1,
            quantity: 1,
          ),
        ],
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.amountTooLarge,
        ),
      );
    });

    // Test 15: Already invoiced cart.

    test('rejects saving or invoicing an invoiced cart', () {
      final cart = createCart(
        status: CartDraftStatus.invoiced,
      );

      expect(
        CartValidator.validateForSave(cart),

        contains(
          CartValidationIssue.alreadyInvoiced,
        ),
      );

      expect(
        CartValidator.validateForInvoice(cart),

        contains(
          CartValidationIssue.alreadyInvoiced,
        ),
      );

      expect(
        CartValidator.canSave(cart),
        isFalse,
      );

      expect(
        CartValidator.canCreateInvoice(cart),
        isFalse,
      );
    });
  });
}