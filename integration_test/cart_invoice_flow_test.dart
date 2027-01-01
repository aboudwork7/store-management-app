import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:store/app/router/app_routes.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/dashboard/presentation/screens/dashboard_screen.dart';

import 'package:store/features/carts/data/dao/cart_draft_dao.dart';
import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';
import 'package:store/features/carts/domain/cart_calculator.dart';

import 'package:store/features/carts/presentation/screens/cart_editor_screen.dart';
import 'package:store/features/carts/presentation/screens/cart_details_screen.dart';

import 'package:store/features/carts/presentation/widgets/customer_selector.dart';
import 'package:store/features/carts/presentation/widgets/product_selector.dart';
import 'package:store/features/carts/presentation/widgets/quantity_selector.dart';

import 'package:store/features/invoices/data/dao/invoice_dao.dart';
import 'package:store/features/invoices/data/models/invoice_model.dart';
import 'package:store/features/invoices/presentation/screens/invoice_details_screen.dart';

// Reuse the working integration test environment.

import 'app_flow_test.dart' as flow;

const productKey = 'remote:1';
const customerKey = 'remote:5';

const productName = 'Integration Product';
const customerName = 'Test Customer';

const unitPriceMinor = 4999;

// Start authenticated application.

Future<void> startAuthenticatedApp(
  WidgetTester tester,
  flow.TestEnvironment environment,
) async {
  await flow.startApp(tester, environment);

  await flow.waitForDashboard(tester);
}

// Get cart localization.

AppLocalizations cartLocalizations(WidgetTester tester) {
  return AppLocalizations.of(tester.element(find.byType(CartEditorScreen)));
}

// Open cart editor using the real application router.

Future<void> openCartEditor(WidgetTester tester) async {
  final navigator = Navigator.of(tester.element(find.byType(DashboardScreen)));

  unawaited(navigator.pushNamed<dynamic>(AppRoutes.cartEditor));

  await flow.waitUntil(
    tester,
    () => find.byType(CustomerSelector).evaluate().isNotEmpty,
  );

  await tester.pumpAndSettle();

  expect(find.byType(CartEditorScreen), findsOneWidget);
}

// Scroll to an editor widget and tap it.

Future<void> tapEditorWidget(WidgetTester tester, Finder finder) async {
  final scrollable = find.descendant(
    of: find.byType(CartEditorScreen),
    matching: find.byType(Scrollable),
  );

  await tester.scrollUntilVisible(finder, 150, scrollable: scrollable);

  await tester.ensureVisible(finder);

  await tester.tap(finder);

  await tester.pumpAndSettle();
}

// Select customer using actual bottom sheet.

Future<void> selectCustomer(WidgetTester tester) async {
  final selector = find.descendant(
    of: find.byType(CustomerSelector),
    matching: find.byType(ListTile),
  );

  await tapEditorWidget(tester, selector);

  final customer = find.descendant(
    of: find.byType(BottomSheet),

    matching: find.widgetWithText(ListTile, customerName),
  );

  await flow.waitUntil(tester, () => customer.evaluate().isNotEmpty);

  await tester.pumpAndSettle();

  await tester.tap(customer);

  await tester.pumpAndSettle();

  expect(
    find.descendant(
      of: find.byType(CustomerSelector),
      matching: find.text(customerName),
    ),
    findsOneWidget,
  );
}

// Select product using actual product picker.

Future<void> selectProduct(WidgetTester tester) async {
  final l10n = cartLocalizations(tester);

  final selector = find.descendant(
    of: find.byType(ProductSelector),

    matching: find.text(l10n.cartSelectProduct),
  );

  await tapEditorWidget(tester, selector);

  final product = find.descendant(
    of: find.byType(BottomSheet),

    matching: find.widgetWithText(ListTile, productName),
  );

  await flow.waitUntil(tester, () => product.evaluate().isNotEmpty);

  await tester.pumpAndSettle();

  await tester.tap(product);

  await tester.pumpAndSettle();
}

// Increase cart item quantity.

Future<void> increaseQuantity(WidgetTester tester) async {
  final l10n = cartLocalizations(tester);

  final increaseButton = find.descendant(
    of: find.byType(QuantitySelector),

    matching: find.byTooltip(l10n.cartIncreaseQuantity),
  );

  await tapEditorWidget(tester, increaseButton);
}

// Apply discount using actual discount dialog.

Future<void> applyDiscount(
  WidgetTester tester, {
  required DiscountType type,
  required String value,
}) async {
  final l10n = cartLocalizations(tester);

  await tapEditorWidget(tester, find.text(l10n.cartEditDiscount));

  expect(find.byType(AlertDialog), findsOneWidget);

  final label = switch (type) {
    DiscountType.none => l10n.cartNoDiscount,

    DiscountType.fixed => l10n.cartFixedDiscount,

    DiscountType.percentage => l10n.cartPercentageDiscount,
  };

  await tester.tap(find.byType(DropdownButtonFormField<DiscountType>));

  await tester.pumpAndSettle();

  await tester.tap(find.text(label).last);

  await tester.pumpAndSettle();

  if (type != DiscountType.none) {
    await tester.enterText(find.byType(TextField), value);

    await tester.pump();
  }

  await confirmDialog(tester);

  expect(find.byType(AlertDialog), findsNothing);
}

// Confirm currently displayed dialog.

Future<void> confirmDialog(WidgetTester tester) async {
  final button = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(FilledButton),
  );

  await tester.tap(button);

  await tester.pumpAndSettle();
}

// Save cart using the editor button.

Future<void> saveCart(WidgetTester tester) async {
  final l10n = cartLocalizations(tester);

  final button = find.widgetWithText(FilledButton, l10n.cartSaveDraft);

  expect(tester.widget<FilledButton>(button).onPressed, isNotNull);

  await tester.tap(button);

  await flow.waitUntil(
    tester,
    () => find.byType(CartEditorScreen).evaluate().isEmpty,
  );

  await tester.pumpAndSettle();

  await flow.waitForDashboard(tester);
}

// Create a complete cart through the UI.

Future<CartDraftModel> createCartThroughUi(
  WidgetTester tester,
  flow.TestEnvironment environment,
) async {
  await openCartEditor(tester);

  await selectCustomer(tester);

  await selectProduct(tester);

  await increaseQuantity(tester);

  await applyDiscount(tester, type: DiscountType.fixed, value: '10.00');

  await saveCart(tester);

  final drafts = await CartDraftDao(
    environment.database,
  ).getAll(accountId: flow.firstUser.id);

  expect(drafts, hasLength(1));

  return drafts.single;
}

// Create fixture directly in SQLite for independent tests.

Future<CartDraftModel> seedCart(flow.TestEnvironment environment) async {
  final draft = CartDraftModel.empty(accountId: flow.firstUser.id).copyWith(
    customerKey: customerKey,
    customerName: customerName,

    discount: DiscountModel.fixed(1000),

    items: [
      CartItemModel(
        productKey: productKey,
        productName: productName,
        unitPriceMinor: unitPriceMinor,
        quantity: 2,
      ),
    ],
  );

  return CartDraftDao(
    environment.database,
  ).saveDraft(accountId: flow.firstUser.id, draft: draft);
}

// Open cart details using application router.

Future<void> openCartDetails(WidgetTester tester, int cartId) async {
  final navigator = Navigator.of(tester.element(find.byType(DashboardScreen)));

  unawaited(
    navigator.pushNamed<dynamic>(
      AppRoutes.cartDetails,
      arguments: 'local:$cartId',
    ),
  );

  await flow.waitUntil(
    tester,
    () => find.byType(CartDetailsScreen).evaluate().isNotEmpty,
  );

  await tester.pumpAndSettle();

  expect(find.byType(CartDetailsScreen), findsOneWidget);
}

// Get cart details localization.

AppLocalizations detailsLocalizations(WidgetTester tester) {
  return AppLocalizations.of(tester.element(find.byType(CartDetailsScreen)));
}

// Read invoice from SQLite.

Future<InvoiceModel> readInvoice(
  flow.TestEnvironment environment,
  int cartId,
) async {
  final invoice = await InvoiceDao(
    environment.database,
  ).getBySourceCartId(accountId: flow.firstUser.id, sourceCartId: cartId);

  expect(invoice, isNotNull);

  return invoice!;
}

// Create invoice using actual cart details screen.

Future<InvoiceModel> createInvoiceThroughUi(
  WidgetTester tester,
  flow.TestEnvironment environment,
  int cartId,
) async {
  final l10n = detailsLocalizations(tester);

  await tester.tap(find.widgetWithText(FilledButton, l10n.cartCreateInvoice));

  await tester.pumpAndSettle();

  expect(find.byType(AlertDialog), findsOneWidget);

  await confirmDialog(tester);

  await flow.waitUntil(
    tester,
    () => find.byType(InvoiceDetailsScreen).evaluate().isNotEmpty,
  );

  await tester.pumpAndSettle();

  final invoice = await readInvoice(environment, cartId);

  expect(find.text(invoice.invoiceNumber), findsOneWidget);

  return invoice;
}

// Get invoice details localization.

AppLocalizations invoiceLocalizations(WidgetTester tester) {
  return AppLocalizations.of(tester.element(find.byType(InvoiceDetailsScreen)));
}

// Return from invoice details to dashboard.

Future<void> returnFromInvoice(WidgetTester tester) async {
  Navigator.of(
    tester.element(find.byType(InvoiceDetailsScreen)),
  ).pop<dynamic>();

  await flow.waitForDashboard(tester);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Cart and Invoice Integration Tests', () {
    // 1. Empty cart validation.

    flow.appTest('prevents saving an empty cart', (tester, environment) async {
      await startAuthenticatedApp(tester, environment);

      await openCartEditor(tester);

      final l10n = cartLocalizations(tester);

      final saveButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, l10n.cartSaveDraft),
      );

      expect(saveButton.onPressed, isNull);

      final drafts = await CartDraftDao(
        environment.database,
      ).getAll(accountId: flow.firstUser.id);

      expect(drafts, isEmpty);
    }, restoredUser: flow.firstUser);

    // 2. Create cart through actual UI.

    flow.appTest(
      'creates and saves cart with customer quantity and discount',
      (tester, environment) async {
        await startAuthenticatedApp(tester, environment);

        final draft = await createCartThroughUi(tester, environment);

        expect(draft.id, isNotNull);

        expect(draft.accountId, flow.firstUser.id);

        expect(draft.customerKey, customerKey);

        expect(draft.customerName, customerName);

        expect(draft.status, CartDraftStatus.draft);

        expect(draft.items, hasLength(1));

        final item = draft.items.single;

        expect(item.productKey, productKey);
        expect(item.productName, productName);
        expect(item.quantity, 2);
        expect(item.unitPriceMinor, 4999);

        expect(draft.discount, DiscountModel.fixed(1000));

        final totals = CartCalculator.calculateDraft(draft);

        expect(totals.subtotalMinor, 9998);
        expect(totals.discountMinor, 1000);
        expect(totals.totalMinor, 8998);
      },
      restoredUser: flow.firstUser,
    );

    // 3. Edit existing cart.

    flow.appTest(
      'edits existing cart quantity and percentage discount',
      (tester, environment) async {
        final original = await seedCart(environment);

        await startAuthenticatedApp(tester, environment);

        await openCartDetails(tester, original.id!);

        final l10n = detailsLocalizations(tester);

        await tester.tap(find.widgetWithText(OutlinedButton, l10n.cartEdit));

        await flow.waitUntil(
          tester,
          () => find.byType(CustomerSelector).evaluate().isNotEmpty,
        );

        await tester.pumpAndSettle();

        // Change quantity from 2 to 3.

        await increaseQuantity(tester);

        // Change fixed discount to 15%.

        await applyDiscount(tester, type: DiscountType.percentage, value: '15');

        await saveCart(tester);

        final updated = await CartDraftDao(
          environment.database,
        ).getById(accountId: flow.firstUser.id, cartId: original.id!);

        expect(updated, isNotNull);

        expect(updated!.id, original.id);

        expect(updated.items.single.quantity, 3);

        expect(updated.discount, DiscountModel.percentage(1500));

        final totals = CartCalculator.calculateDraft(updated);

        expect(totals.subtotalMinor, 14997);
        expect(totals.discountMinor, 2250);
        expect(totals.totalMinor, 12747);
      },
      restoredUser: flow.firstUser,
    );

    // 4. Cancel invoice creation.

    flow.appTest(
      'cancels invoice confirmation without modifying cart',
      (tester, environment) async {
        final draft = await seedCart(environment);

        await startAuthenticatedApp(tester, environment);

        await openCartDetails(tester, draft.id!);

        final l10n = detailsLocalizations(tester);

        await tester.tap(
          find.widgetWithText(FilledButton, l10n.cartCreateInvoice),
        );

        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),

            matching: find.text(l10n.cancel),
          ),
        );

        await tester.pumpAndSettle();

        final invoices = await InvoiceDao(
          environment.database,
        ).getAll(accountId: flow.firstUser.id);

        expect(invoices, isEmpty);

        final currentDraft = await CartDraftDao(
          environment.database,
        ).getById(accountId: flow.firstUser.id, cartId: draft.id!);

        expect(currentDraft?.status, CartDraftStatus.draft);
      },
      restoredUser: flow.firstUser,
    );

    // 5. Complete cart-to-invoice workflow.

    flow.appTest(
      'creates invoice from saved cart with correct totals',
      (tester, environment) async {
        await startAuthenticatedApp(tester, environment);

        final draft = await createCartThroughUi(tester, environment);

        await openCartDetails(tester, draft.id!);

        final invoice = await createInvoiceThroughUi(
          tester,
          environment,
          draft.id!,
        );

        expect(invoice.accountId, flow.firstUser.id);

        expect(invoice.sourceCartId, draft.id);

        expect(invoice.customerKey, customerKey);

        expect(invoice.customerName, customerName);

        expect(invoice.customerSnapshot['email'], 'customer@example.com');

        expect(invoice.currencyCode, 'USD');

        expect(invoice.status, InvoiceStatus.draft);

        expect(invoice.subtotalMinor, 9998);
        expect(invoice.discountMinor, 1000);
        expect(invoice.totalMinor, 8998);

        expect(invoice.items, hasLength(1));

        expect(invoice.items.single.quantity, 2);

        expect(invoice.items.single.unitPriceMinor, 4999);

        expect(invoice.items.single.lineTotalMinor, 9998);

        final savedCart = await CartDraftDao(
          environment.database,
        ).getById(accountId: flow.firstUser.id, cartId: draft.id!);

        expect(savedCart?.status, CartDraftStatus.invoiced);
      },
      restoredUser: flow.firstUser,
    );

    // 6. Approve and cancel invoice.

    flow.appTest(
      'approves and cancels invoice through details screen',
      (tester, environment) async {
        final draft = await seedCart(environment);

        await startAuthenticatedApp(tester, environment);

        await openCartDetails(tester, draft.id!);

        final original = await createInvoiceThroughUi(
          tester,
          environment,
          draft.id!,
        );

        final l10n = invoiceLocalizations(tester);

        // Approve draft invoice.

        await tester.tap(
          find.widgetWithText(FilledButton, l10n.invoiceApprove),
        );

        await tester.pumpAndSettle();

        await confirmDialog(tester);

        final approved = await readInvoice(environment, draft.id!);

        expect(approved.status, InvoiceStatus.approved);

        expect(approved.totalMinor, original.totalMinor);

        expect(find.text(l10n.invoiceApprove), findsNothing);

        // Cancel approved invoice.

        await tester.tap(
          find.widgetWithText(OutlinedButton, l10n.invoiceCancel),
        );

        await tester.pumpAndSettle();

        await confirmDialog(tester);

        final cancelled = await readInvoice(environment, draft.id!);

        expect(cancelled.status, InvoiceStatus.cancelled);

        expect(cancelled.totalMinor, original.totalMinor);

        expect(
          find.widgetWithText(FilledButton, l10n.invoiceApprove),
          findsNothing,
        );

        expect(
          find.widgetWithText(OutlinedButton, l10n.invoiceCancel),
          findsNothing,
        );
      },
      restoredUser: flow.firstUser,
    );

    // 7. Prevent duplicate invoices.

    flow.appTest(
      'prevents duplicate invoice creation for same cart',
      (tester, environment) async {
        final draft = await seedCart(environment);

        await startAuthenticatedApp(tester, environment);

        await openCartDetails(tester, draft.id!);

        final original = await createInvoiceThroughUi(
          tester,
          environment,
          draft.id!,
        );

        await returnFromInvoice(tester);

        // Open the already invoiced cart again.

        await openCartDetails(tester, draft.id!);

        final l10n = detailsLocalizations(tester);

        expect(find.text(l10n.cartCreateInvoice), findsNothing);

        expect(find.text(l10n.cartViewInvoice), findsOneWidget);

        final screen = tester.widget<CartDetailsScreen>(
          find.byType(CartDetailsScreen),
        );

        // Also verify repository-level protection.

        await expectLater(
          screen.invoicesRepository.createInvoiceFromCart(draft.id!),
          throwsA(
            isA<InvoiceDaoException>().having(
              (error) => error.type,
              'type',
              InvoiceDaoError.alreadyInvoiced,
            ),
          ),
        );

        final invoices = await InvoiceDao(
          environment.database,
        ).getAll(accountId: flow.firstUser.id);

        expect(invoices, hasLength(1));

        expect(invoices.single.id, original.id);
      },
      restoredUser: flow.firstUser,
    );

    // 8. Account isolation for carts and invoices.

    flow.appTest(
      'isolates saved carts and invoices between accounts',
      (tester, environment) async {
        final draft = await seedCart(environment);

        await startAuthenticatedApp(tester, environment);

        await openCartDetails(tester, draft.id!);

        await createInvoiceThroughUi(tester, environment, draft.id!);

        final cartDao = CartDraftDao(environment.database);

        final invoiceDao = InvoiceDao(environment.database);

        final firstAccountCarts = await cartDao.getAll(
          accountId: flow.firstUser.id,
        );

        final secondAccountCarts = await cartDao.getAll(
          accountId: flow.secondUser.id,
        );

        expect(firstAccountCarts, hasLength(1));

        expect(secondAccountCarts, isEmpty);

        final firstAccountInvoices = await invoiceDao.getAll(
          accountId: flow.firstUser.id,
        );

        final secondAccountInvoices = await invoiceDao.getAll(
          accountId: flow.secondUser.id,
        );

        expect(firstAccountInvoices, hasLength(1));

        expect(secondAccountInvoices, isEmpty);

        expect(
          await cartDao.getById(
            accountId: flow.secondUser.id,
            cartId: draft.id!,
          ),
          isNull,
        );

        expect(
          await invoiceDao.getBySourceCartId(
            accountId: flow.secondUser.id,
            sourceCartId: draft.id!,
          ),
          isNull,
        );
      },
      restoredUser: flow.firstUser,
    );
  });
}
