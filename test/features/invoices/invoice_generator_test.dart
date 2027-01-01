import 'package:flutter_test/flutter_test.dart';

import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';
import 'package:store/features/carts/domain/cart_validator.dart';

import 'package:store/features/invoices/data/models/invoice_model.dart';
import 'package:store/features/invoices/data/models/invoice_item_model.dart';
import 'package:store/features/invoices/domain/invoice_generator.dart';

CartDraftModel createDraft({
  int? id = 42,
  CartDraftStatus status = CartDraftStatus.draft,
  List<CartItemModel>? items,
}) {
  final date = DateTime.utc(2026, 12, 24);

  return CartDraftModel(
    id: id,

    accountId: 1,

    customerKey: 'remote:10',

    customerName: 'Test customer',

    currencyCode: 'USD',

    discount: DiscountModel.percentage(1000),

    status: status,

    createdAt: date,

    updatedAt: date,

    items: items ??
        [
          CartItemModel(
            productKey: 'remote:1',
            productName: 'Product A',
            unitPriceMinor: 1500,
            quantity: 2,
          ),

          CartItemModel(
            productKey: 'remote:2',
            productName: 'Product B',
            unitPriceMinor: 1000,
            quantity: 2,
          ),
        ],
  );
}

InvoiceModel createInvoice({
  CartDraftModel? draft,

  Map<String, int> availableStock = const {
    'remote:1': 10,
    'remote:2': 10,
  },

  Map<String, Object?> customerSnapshot = const {},
}) {
  return InvoiceGenerator.generate(
    draft: draft ?? createDraft(),

    availableStock: availableStock,

    customerSnapshot: customerSnapshot,

    createdAt: DateTime.utc(2026, 12, 24),
  );
}

Matcher generationError(
  InvoiceGenerationError type, {
  CartValidationIssue? issue,
}) {
  final matcher =
      isA<InvoiceGenerationException>().having(
    (error) => error.type,
    'type',
    type,
  );

  if (issue == null) {
    return matcher;
  }

  return matcher.having(
    (error) => error.issues,
    'issues',
    contains(issue),
  );
}

void main() {
  group('InvoiceGenerator', () {
    // Test 1: Invoice number.

    test('generates deterministic invoice numbers', () {
      final number =
          InvoiceGenerator.generateInvoiceNumber(
        accountId: 1,
        sourceCartId: 42,
      );

      expect(
        number,
        'INV-1-000042',
      );

      expect(
        InvoiceGenerator.generateInvoiceNumber(
          accountId: 2,
          sourceCartId: 42,
        ),

        isNot(number),
      );

      expect(
        InvoiceGenerator.generateInvoiceNumber(
          accountId: 1,
          sourceCartId: 43,
        ),

        isNot(number),
      );
    });

    // Test 2: Invalid invoice identifiers.

    test('rejects invalid account or cart IDs', () {
      expect(
        () => InvoiceGenerator.generateInvoiceNumber(
          accountId: 0,
          sourceCartId: 42,
        ),

        throwsArgumentError,
      );

      expect(
        () => InvoiceGenerator.generateInvoiceNumber(
          accountId: 1,
          sourceCartId: -1,
        ),

        throwsArgumentError,
      );
    });

    // Test 3: Valid invoice generation.

    test('generates invoice with correct totals', () {
      final invoice = createInvoice();

      expect(invoice.id, isNull);

      expect(invoice.accountId, 1);

      expect(invoice.sourceCartId, 42);

      expect(
        invoice.invoiceNumber,
        'INV-1-000042',
      );

      expect(invoice.customerKey, 'remote:10');

      expect(invoice.customerName, 'Test customer');

      expect(invoice.currencyCode, 'USD');

      expect(invoice.subtotalMinor, 5000);

      expect(invoice.discountMinor, 500);

      expect(invoice.totalMinor, 4500);

      expect(invoice.totalProducts, 2);

      expect(invoice.totalQuantity, 4);

      expect(invoice.status, InvoiceStatus.draft);

      expect(
        invoice.createdAt,
        DateTime.utc(2026, 12, 24),
      );
    });

    // Test 4: Customer snapshot.

    test('preserves customer snapshot and correct identity', () {
      final invoice = createInvoice(
        customerSnapshot: {
          'email': 'test@example.com',

          'phone': '123456789',

          'customer_key': 'incorrect-key',

          'customer_name': 'Incorrect name',
        },
      );

      final snapshot = invoice.customerSnapshot;

      expect(
        snapshot['customer_key'],
        'remote:10',
      );

      expect(
        snapshot['customer_name'],
        'Test customer',
      );

      expect(
        snapshot['email'],
        'test@example.com',
      );

      expect(
        snapshot['phone'],
        '123456789',
      );
    });

    // Test 5: Preserve invoice item prices.

    test('preserves item prices after cart modification', () {
      final draft = createDraft();

      final invoice = createInvoice(
        draft: draft,
      );

      final updatedDraft = draft.copyWith(
        items: [
          draft.items.first.copyWith(
            unitPriceMinor: 2500,
          ),

          draft.items[1],
        ],
      );

      expect(
        updatedDraft.items.first.unitPriceMinor,
        2500,
      );

      expect(
        invoice.items.first.unitPriceMinor,
        1500,
      );

      expect(
        invoice.items.first.lineTotalMinor,
        3000,
      );

      expect(invoice.totalMinor, 4500);
    });

    // Test 6: Unsaved cart.

    test('rejects invoice generation from unsaved cart', () {
      final draft = createDraft(
        id: null,
      );

      expect(
        () => createInvoice(
          draft: draft,
        ),

        throwsA(
          generationError(
            InvoiceGenerationError.invalidCart,

            issue:
                CartValidationIssue.draftMustBeSaved,
          ),
        ),
      );
    });

    // Test 7: Already invoiced cart.

    test('rejects an already invoiced cart', () {
      final draft = createDraft(
        status: CartDraftStatus.invoiced,
      );

      expect(
        () => createInvoice(
          draft: draft,
        ),

        throwsA(
          generationError(
            InvoiceGenerationError.invalidCart,

            issue:
                CartValidationIssue.alreadyInvoiced,
          ),
        ),
      );
    });

    // Test 8: Empty cart.

    test('rejects invoice generation from an empty cart', () {
      final draft = createDraft(
        items: [],
      );

      expect(
        () => createInvoice(
          draft: draft,
        ),

        throwsA(
          generationError(
            InvoiceGenerationError.invalidCart,

            issue:
                CartValidationIssue.itemsRequired,
          ),
        ),
      );
    });

    // Test 9: Insufficient stock.

    test('rejects invoice when stock is insufficient', () {
      expect(
        () => createInvoice(
          availableStock: {
            'remote:1': 1,
            'remote:2': 10,
          },
        ),

        throwsA(
          generationError(
            InvoiceGenerationError.invalidCart,

            issue:
                CartValidationIssue.insufficientStock,
          ),
        ),
      );
    });

    // Test 10: Missing stock verification.

    test('rejects invoice when stock is not verified', () {
      expect(
        () => createInvoice(
          availableStock: {
            'remote:1': 10,
          },
        ),

        throwsA(
          generationError(
            InvoiceGenerationError.stockNotVerified,
          ),
        ),
      );
    });

    // Test 11: Invalid customer snapshot.

    test('rejects unsupported customer snapshot data', () {
      expect(
        () => createInvoice(
          customerSnapshot: {
            'invalid_object': Object(),
          },
        ),

        throwsA(
          generationError(
            InvoiceGenerationError.invalidCustomerSnapshot,
          ),
        ),
      );
    });

    // Test 12: Invoice status transitions.

    test('enforces all invoice status transition rules', () {
      for (final from in InvoiceStatus.values) {
        for (final to in InvoiceStatus.values) {
          final expected =
              (from == InvoiceStatus.draft &&
                  (to == InvoiceStatus.approved ||
                      to == InvoiceStatus.cancelled)) ||
              (from == InvoiceStatus.approved &&
                  to == InvoiceStatus.cancelled);

          expect(
            InvoiceGenerator.canTransition(
              from: from,
              to: to,
            ),

            expected,

            reason: '${from.name} -> ${to.name}',
          );
        }
      }
    });
  });

  group('Invoice models', () {
    // Test 13: Database serialization.

    test('serializes and restores invoice data correctly', () {
      final original = createInvoice().copyWith(
        id: 7,
      );

      final invoiceMap = original.toMap();

      final restoredItems = original.items.map(
        (item) {
          final itemMap = item.toMap(
            invoiceId: 7,
          );

          return InvoiceItemModel.fromMap(
            itemMap,
          );
        },
      ).toList();

      final restored = InvoiceModel.fromMap(
        invoiceMap,

        items: restoredItems,
      );

      expect(restored, original);

      expect(restored.id, 7);

      expect(restored.totalMinor, 4500);
    });

    // Test 14: Invalid invoice total.

    test('rejects an inconsistent invoice total', () {
      final invoice = createInvoice();

      final map = invoice.toMap();

      map['total_minor'] = 9999;

      expect(
        () => InvoiceModel.fromMap(
          map,

          items: invoice.items,
        ),

        throwsArgumentError,
      );
    });

    // Test 15: Invalid stored item total.

    test('rejects an incorrect stored invoice item total', () {
      final invoice = createInvoice();

      final map = invoice.items.first.toMap(
        invoiceId: 7,
      );

      map['line_total_minor'] = 9999;

      expect(
        () => InvoiceItemModel.fromMap(map),

        throwsStateError,
      );
    });
  });
}