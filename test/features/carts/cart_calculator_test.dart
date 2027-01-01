import 'package:flutter_test/flutter_test.dart';

import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';

import 'package:store/features/carts/domain/cart_calculator.dart';
import 'package:store/features/carts/domain/cart_totals.dart';

CartItemModel createItem({
  String productKey = 'remote:1',
  required int unitPriceMinor,
  int quantity = 1,
}) {
  return CartItemModel(
    productKey: productKey,
    productName: 'Test product',
    unitPriceMinor: unitPriceMinor,
    quantity: quantity,
  );
}

void main() {
  group('CartCalculator', () {
    // Test 1: Empty cart.

    test('returns zero totals for an empty cart', () {
      final result = CartCalculator.calculate(
        items: [],
      );

      expect(
        result,
        const CartTotals.empty(),
      );
    });

    // Test 2: Calculate a single item.

    test('calculates item price multiplied by quantity', () {
      final item = createItem(
        unitPriceMinor: 1500,
        quantity: 3,
      );

      expect(
        item.lineTotalMinor,
        4500,
      );

      expect(
        CartCalculator.calculateSubtotal([item]),
        4500,
      );
    });

    // Test 3: Multiple items.

    test('calculates totals for multiple products', () {
      final items = [
        createItem(
          productKey: 'remote:1',
          unitPriceMinor: 1999,
          quantity: 2,
        ),

        createItem(
          productKey: 'remote:2',
          unitPriceMinor: 500,
          quantity: 3,
        ),
      ];

      final result = CartCalculator.calculate(
        items: items,
      );

      expect(result.subtotalMinor, 5498);
      expect(result.discountMinor, 0);
      expect(result.totalMinor, 5498);
      expect(result.totalProducts, 2);
      expect(result.totalQuantity, 5);
    });

    // Test 4: Fixed discount.

    test('calculates fixed amount discount', () {
      final result = CartCalculator.calculate(
        items: [
          createItem(
            unitPriceMinor: 10000,
          ),
        ],

        discount: DiscountModel.fixed(1500),
      );

      expect(result.subtotalMinor, 10000);
      expect(result.discountMinor, 1500);
      expect(result.totalMinor, 8500);
    });

    // Test 5: Percentage discount.

    test('calculates percentage discount', () {
      final result = CartCalculator.calculate(
        items: [
          createItem(
            unitPriceMinor: 10000,
          ),
        ],

        discount: DiscountModel.percentage(1000),
      );

      expect(result.discountMinor, 1000);
      expect(result.totalMinor, 9000);
    });

    // Test 6: Fractional percentage.

    test('supports fractional percentage discounts', () {
      final result = CartCalculator.calculate(
        items: [
          createItem(
            unitPriceMinor: 10000,
          ),
        ],

        discount: DiscountModel.percentage(2550),
      );

      expect(result.discountMinor, 2550);
      expect(result.totalMinor, 7450);
    });

    // Test 7: Monetary rounding.

    test('rounds percentage discount correctly', () {
      final roundedUp = CartCalculator.calculate(
        items: [
          createItem(
            unitPriceMinor: 105,
          ),
        ],

        discount: DiscountModel.percentage(1000),
      );

      final roundedDown = CartCalculator.calculate(
        items: [
          createItem(
            unitPriceMinor: 104,
          ),
        ],

        discount: DiscountModel.percentage(1000),
      );

      expect(roundedUp.discountMinor, 11);
      expect(roundedUp.totalMinor, 94);

      expect(roundedDown.discountMinor, 10);
      expect(roundedDown.totalMinor, 94);
    });

    // Test 8: Full discount.

    test('allows a full discount without negative totals', () {
      final item = createItem(
        unitPriceMinor: 5000,
      );

      final percentageResult =
          CartCalculator.calculate(
        items: [item],

        discount: DiscountModel.percentage(10000),
      );

      final fixedResult =
          CartCalculator.calculate(
        items: [item],

        discount: DiscountModel.fixed(5000),
      );

      expect(percentageResult.totalMinor, 0);
      expect(percentageResult.discountMinor, 5000);

      expect(fixedResult.totalMinor, 0);
      expect(fixedResult.discountMinor, 5000);
    });

    // Test 9: Fixed discount greater than subtotal.

    test('rejects discount greater than subtotal', () {
      expect(
        () => CartCalculator.calculate(
          items: [
            createItem(
              unitPriceMinor: 1000,
            ),
          ],

          discount: DiscountModel.fixed(1500),
        ),

        throwsA(
          isA<CartCalculationException>().having(
            (error) => error.type,
            'type',
            CartCalculationError.invalidDiscount,
          ),
        ),
      );
    });

    // Test 10: Invalid discounts.

    test('rejects invalid discount values', () {
      expect(
        () => DiscountModel.fixed(-1),
        throwsArgumentError,
      );

      expect(
        () => DiscountModel.percentage(-100),
        throwsArgumentError,
      );

      expect(
        () => DiscountModel.percentage(10001),
        throwsArgumentError,
      );
    });

    // Test 11: Invalid cart items.

    test('rejects invalid prices and quantities', () {
      expect(
        () => createItem(
          unitPriceMinor: -100,
        ),
        throwsArgumentError,
      );

      expect(
        () => createItem(
          unitPriceMinor: 100,
          quantity: 0,
        ),
        throwsArgumentError,
      );

      expect(
        () => createItem(
          unitPriceMinor: 100,
          quantity: -1,
        ),
        throwsArgumentError,
      );

      expect(
        () => createItem(
          unitPriceMinor: CartItemModel.maxMinorAmount,
          quantity: 2,
        ),
        throwsArgumentError,
      );
    });

    // Test 12: Subtotal overflow.

    test('rejects subtotal above the safe maximum', () {
      final items = [
        createItem(
          productKey: 'remote:1',
          unitPriceMinor: CartItemModel.maxMinorAmount,
        ),

        createItem(
          productKey: 'remote:2',
          unitPriceMinor: 1,
        ),
      ];

      expect(
        () => CartCalculator.calculateSubtotal(items),

        throwsA(
          isA<CartCalculationException>().having(
            (error) => error.type,
            'type',
            CartCalculationError.amountTooLarge,
          ),
        ),
      );
    });

    // Test 13: Quantity overflow.

    test('rejects quantities above the safe maximum', () {
      final items = [
        createItem(
          productKey: 'remote:1',
          unitPriceMinor: 0,
          quantity: CartItemModel.maxMinorAmount,
        ),

        createItem(
          productKey: 'remote:2',
          unitPriceMinor: 0,
          quantity: 1,
        ),
      ];

      expect(
        () => CartCalculator.calculateTotalQuantity(
          items,
        ),

        throwsA(
          isA<CartCalculationException>().having(
            (error) => error.type,
            'type',
            CartCalculationError.amountTooLarge,
          ),
        ),
      );
    });

    // Test 14: Maximum safe monetary amount.

    test('calculates full discount at maximum safe amount', () {
      const maximum =
          CartItemModel.maxMinorAmount;

      final discount =
          CartCalculator.calculateDiscount(
        subtotalMinor: maximum,

        discount: DiscountModel.percentage(10000),
      );

      expect(discount, maximum);
    });

    // Test 15: Ignore remote display totals.

    test('calculates actual totals instead of remote display totals', () {
      final item = CartItemModel(
        productKey: 'remote:1',
        productName: 'Test product',

        unitPriceMinor: 1000,

        quantity: 2,

        remoteTotalMinor: 3000,

        remoteDiscountedTotalMinor: 2500,
      );

      final result = CartCalculator.calculate(
        items: [item],
      );

      expect(item.displayTotalMinor, 3000);

      expect(item.displayDiscountedTotalMinor, 2500);

      expect(result.subtotalMinor, 2000);

      expect(result.totalMinor, 2000);
    });
  });
}