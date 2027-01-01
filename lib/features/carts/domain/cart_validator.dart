import '../data/models/cart_draft_model.dart';

import 'cart_calculator.dart';

enum CartValidationIssue {
  invalidAccount,
  invalidDraftId,
  customerRequired,
  itemsRequired,
  invalidCurrency,
  invalidProductKey,
  invalidProductName,
  duplicateProduct,
  invalidQuantity,
  invalidPrice,
  insufficientStock,
  invalidDiscount,
  amountTooLarge,
  alreadyInvoiced,
  draftMustBeSaved,
}

class CartValidator {
  CartValidator._();

  // Validate a cart draft before saving.
  static List<CartValidationIssue> validateForSave(
    CartDraftModel cart, {
    Map<String, int>? availableStock,
  }) {
    final issues = <CartValidationIssue>{};

    if (cart.accountId <= 0) {
      issues.add(CartValidationIssue.invalidAccount);
    }

    final id = cart.id;

    if (id != null && id <= 0) {
      issues.add(CartValidationIssue.invalidDraftId);
    }

    if (cart.isInvoiced) {
      issues.add(CartValidationIssue.alreadyInvoiced);
    }

    if (!cart.hasCustomer ||
        !_isValidRecordKey(cart.customerKey)) {
      issues.add(CartValidationIssue.customerRequired);
    }

    if (cart.currencyCode != 'USD') {
      issues.add(CartValidationIssue.invalidCurrency);
    }

    if (cart.items.isEmpty) {
      issues.add(CartValidationIssue.itemsRequired);
    }

    final productKeys = <String>{};

    for (final item in cart.items) {
      if (!_isValidRecordKey(item.productKey)) {
        issues.add(
          CartValidationIssue.invalidProductKey,
        );
      }

      if (item.productName.trim().isEmpty) {
        issues.add(
          CartValidationIssue.invalidProductName,
        );
      }

      if (!productKeys.add(item.productKey)) {
        issues.add(
          CartValidationIssue.duplicateProduct,
        );
      }

      if (item.quantity <= 0) {
        issues.add(
          CartValidationIssue.invalidQuantity,
        );
      }

      if (item.unitPriceMinor < 0) {
        issues.add(
          CartValidationIssue.invalidPrice,
        );
      }

      final stock = availableStock?[item.productKey];

      if (stock != null && item.quantity > stock) {
        issues.add(
          CartValidationIssue.insufficientStock,
        );
      }
    }

    try {
      CartCalculator.calculateDraft(cart);
    } on CartCalculationException catch (error) {
      switch (error.type) {
        case CartCalculationError.invalidDiscount:
          issues.add(
            CartValidationIssue.invalidDiscount,
          );
          break;

        case CartCalculationError.amountTooLarge:
          issues.add(
            CartValidationIssue.amountTooLarge,
          );
          break;
      }
    }

    return List.unmodifiable(issues);
  }

  // Validate a cart before creating an invoice.
  static List<CartValidationIssue> validateForInvoice(
    CartDraftModel cart, {
    Map<String, int>? availableStock,
  }) {
    final issues = <CartValidationIssue>{
      ...validateForSave(
        cart,
        availableStock: availableStock,
      ),
    };

    final id = cart.id;

    if (id == null || id <= 0) {
      issues.add(
        CartValidationIssue.draftMustBeSaved,
      );
    }

    return List.unmodifiable(issues);
  }

  // Check whether a draft can be saved.
  static bool canSave(
    CartDraftModel cart, {
    Map<String, int>? availableStock,
  }) {
    return validateForSave(
      cart,
      availableStock: availableStock,
    ).isEmpty;
  }

  // Check whether an invoice can be created.
  static bool canCreateInvoice(
    CartDraftModel cart, {
    Map<String, int>? availableStock,
  }) {
    return validateForInvoice(
      cart,
      availableStock: availableStock,
    ).isEmpty;
  }

  static bool _isValidRecordKey(String key) {
    if (key.startsWith('remote:')) {
      final id = int.tryParse(
        key.substring('remote:'.length),
      );

      return id != null &&
          id > 0 &&
          key == 'remote:$id';
    }

    return key.startsWith('local:') &&
        key.length > 'local:'.length;
  }
}