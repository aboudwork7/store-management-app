import '../data/models/cart_draft_model.dart';
import '../data/models/cart_item_model.dart';
import '../data/models/discount_model.dart';

import 'cart_totals.dart';

enum CartCalculationError {
  invalidDiscount,
  amountTooLarge,
}

class CartCalculationException implements Exception {
  final CartCalculationError type;

  const CartCalculationException(this.type);
}

class CartCalculator {
  CartCalculator._();

  static const int _maxAmount =
      CartItemModel.maxMinorAmount;

  static const int _basisPointsDivisor = 10000;

  // Calculate subtotal without any discount.
  static int calculateSubtotal(
    List<CartItemModel> items,
  ) {
    int subtotal = 0;

    for (final item in items) {
      final lineTotal = item.lineTotalMinor;

      if (subtotal > _maxAmount - lineTotal) {
        throw const CartCalculationException(
          CartCalculationError.amountTooLarge,
        );
      }

      subtotal += lineTotal;
    }

    return subtotal;
  }

  // Calculate total quantities.
  static int calculateTotalQuantity(
    List<CartItemModel> items,
  ) {
    int totalQuantity = 0;

    for (final item in items) {
      if (totalQuantity > _maxAmount - item.quantity) {
        throw const CartCalculationException(
          CartCalculationError.amountTooLarge,
        );
      }

      totalQuantity += item.quantity;
    }

    return totalQuantity;
  }

  // Calculate percentage discounts safely.
  static int _calculatePercentageDiscount(
    int subtotal,
    int basisPoints,
  ) {
    if (basisPoints < 0 ||
        basisPoints > _basisPointsDivisor) {
      throw const CartCalculationException(
        CartCalculationError.invalidDiscount,
      );
    }

    final whole = subtotal ~/ _basisPointsDivisor;

    final remainder = subtotal % _basisPointsDivisor;

    return (whole * basisPoints) +
        ((remainder * basisPoints + 5000) ~/
            _basisPointsDivisor);
  }

  // Calculate the discount amount.
  static int calculateDiscount({
    required int subtotalMinor,
    required DiscountModel discount,
  }) {
    if (subtotalMinor < 0 ||
        subtotalMinor > _maxAmount) {
      throw const CartCalculationException(
        CartCalculationError.amountTooLarge,
      );
    }

    switch (discount.type) {
      case DiscountType.none:
        return 0;

      case DiscountType.fixed:
        if (discount.value < 0 ||
            discount.value > subtotalMinor) {
          throw const CartCalculationException(
            CartCalculationError.invalidDiscount,
          );
        }

        return discount.value;

      case DiscountType.percentage:
        return _calculatePercentageDiscount(
          subtotalMinor,
          discount.value,
        );
    }
  }

  // Calculate all cart totals.
  static CartTotals calculate({
    required List<CartItemModel> items,
    DiscountModel discount = const DiscountModel.none(),
  }) {
    final subtotal = calculateSubtotal(items);

    final discountAmount = calculateDiscount(
      subtotalMinor: subtotal,
      discount: discount,
    );

    return CartTotals(
      subtotalMinor: subtotal,
      discountMinor: discountAmount,
      totalMinor: subtotal - discountAmount,
      totalProducts: items.length,
      totalQuantity: calculateTotalQuantity(items),
    );
  }

  // Calculate totals from a cart draft.
  static CartTotals calculateDraft(
    CartDraftModel draft,
  ) {
    return calculate(
      items: draft.items,
      discount: draft.discount,
    );
  }
}