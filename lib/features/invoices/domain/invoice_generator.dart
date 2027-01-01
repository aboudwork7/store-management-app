import 'dart:convert';

import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/domain/cart_calculator.dart';
import 'package:store/features/carts/domain/cart_validator.dart';

import '../data/models/invoice_model.dart';
import '../data/models/invoice_item_model.dart';

enum InvoiceGenerationError {
  invalidCart,
  stockNotVerified,
  calculationFailed,
  invalidCustomerSnapshot,
}

class InvoiceGenerationException implements Exception {
  final InvoiceGenerationError type;

  final List<CartValidationIssue> issues;

  InvoiceGenerationException(
    this.type, {
    List<CartValidationIssue> issues = const [],
  }) : issues = List.unmodifiable(issues);

  @override
  String toString() {
    return 'InvoiceGenerationException(${type.name})';
  }
}

class InvoiceGenerator {
  InvoiceGenerator._();

  // Generate a unique invoice number

  static String generateInvoiceNumber({
    required int accountId,
    required int sourceCartId,
  }) {
    if (accountId <= 0 || sourceCartId <= 0) {
      throw ArgumentError(
        'Invalid account or cart ID',
      );
    }

    final cartNumber = sourceCartId
        .toString()
        .padLeft(6, '0');

    return 'INV-$accountId-$cartNumber';
  }

  // Generate invoice from a saved cart

  static InvoiceModel generate({
    required CartDraftModel draft,

    required Map<String, int> availableStock,

    Map<String, Object?> customerSnapshot = const {},

    DateTime? createdAt,
  }) {
    // Validate cart

    final issues = CartValidator.validateForInvoice(
      draft,

      availableStock: availableStock,
    );

    if (issues.isNotEmpty) {
      throw InvoiceGenerationException(
        InvoiceGenerationError.invalidCart,

        issues: issues,
      );
    }

    // Ensure that the cart is saved

    final cartId = draft.id;

    if (cartId == null || cartId <= 0) {
      throw InvoiceGenerationException(
        InvoiceGenerationError.invalidCart,

        issues: [
          CartValidationIssue.draftMustBeSaved,
        ],
      );
    }

    // Ensure all product stock values are available

    for (final item in draft.items) {
      final stock = availableStock[item.productKey];

      if (stock == null || stock < 0) {
        throw InvoiceGenerationException(
          InvoiceGenerationError.stockNotVerified,
        );
      }

      if (item.quantity > stock) {
        throw InvoiceGenerationException(
          InvoiceGenerationError.invalidCart,

          issues: [
            CartValidationIssue.insufficientStock,
          ],
        );
      }
    }

    // Build customer snapshot

    final snapshot = <String, Object?>{
      ...customerSnapshot,

      'customer_key': draft.customerKey,

      'customer_name': draft.customerName,
    };

    final String snapshotJson;

    try {
      snapshotJson = jsonEncode(snapshot);
    } on JsonUnsupportedObjectError {
      throw InvoiceGenerationException(
        InvoiceGenerationError.invalidCustomerSnapshot,
      );
    }

    // Calculate invoice totals

    try {
      final totals =
          CartCalculator.calculateDraft(draft);

      // Copy cart items to invoice items

      final invoiceItems = draft.items
          .map(InvoiceItemModel.fromCartItem)
          .toList();

      // Generate invoice

      return InvoiceModel(
        accountId: draft.accountId,

        sourceCartId: cartId,

        invoiceNumber: generateInvoiceNumber(
          accountId: draft.accountId,
          sourceCartId: cartId,
        ),

        customerKey: draft.customerKey,

        customerName: draft.customerName,

        customerSnapshotJson: snapshotJson,

        currencyCode: draft.currencyCode,

        subtotalMinor: totals.subtotalMinor,

        discountMinor: totals.discountMinor,

        totalMinor: totals.totalMinor,

        status: InvoiceStatus.draft,

        createdAt:
            (createdAt ?? DateTime.now()).toUtc(),

        items: invoiceItems,
      );
    } on CartCalculationException {
      throw InvoiceGenerationException(
        InvoiceGenerationError.calculationFailed,
      );
    } on ArgumentError {
      throw InvoiceGenerationException(
        InvoiceGenerationError.calculationFailed,
      );
    }
  }

  // Invoice status transition rules

  static bool canTransition({
    required InvoiceStatus from,
    required InvoiceStatus to,
  }) {
    if (from == to) {
      return false;
    }

    return switch (from) {
      InvoiceStatus.draft =>
        to == InvoiceStatus.approved ||
        to == InvoiceStatus.cancelled,

      InvoiceStatus.approved =>
        to == InvoiceStatus.cancelled,

      InvoiceStatus.cancelled => false,
    };
  }
}