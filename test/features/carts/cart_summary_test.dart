import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/carts/data/models/discount_model.dart';
import 'package:store/features/carts/domain/cart_totals.dart';
import 'package:store/features/carts/presentation/widgets/cart_summary.dart';

void main() {
  const sampleTotals = CartTotals(
    subtotalMinor: 15000,
    discountMinor: 2500,
    totalMinor: 12500,
    totalProducts: 3,
    totalQuantity: 7,
  );

  const totalsWithoutDiscount = CartTotals(
    subtotalMinor: 15000,
    discountMinor: 0,
    totalMinor: 15000,
    totalProducts: 3,
    totalQuantity: 7,
  );

  // Build cart summary.

  Future<void> pumpSummary(
    WidgetTester tester, {
    CartTotals? totals = sampleTotals,
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
    String currencyCode = 'USD',
    DiscountModel discount = const DiscountModel.none(),
    ValueChanged<DiscountModel>? onDiscountChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,

        locale: locale,

        theme: ThemeData(
          brightness: brightness,
          useMaterial3: true,
        ),

        localizationsDelegates:
            AppLocalizations.localizationsDelegates,

        supportedLocales:
            AppLocalizations.supportedLocales,

        home: Scaffold(
          body: SingleChildScrollView(
            child: Center(
              child: SizedBox(
                width: 480,

                child: CartSummary(
                  totals: totals,
                  currencyCode: currencyCode,
                  discount: discount,
                  onDiscountChanged: onDiscountChanged,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  // Get current localization.

  AppLocalizations localizations(
    WidgetTester tester,
  ) {
    return AppLocalizations.of(
      tester.element(
        find.byType(CartSummary),
      ),
    );
  }

  // Format a monetary amount.

  String money(
    int amountMinor, {
    String locale = 'en',
    String currency = 'USD',
  }) {
    return NumberFormat.simpleCurrency(
      name: currency,
      locale: locale,
    ).format(amountMinor / 100);
  }

  // Verify a specific summary row.

  void expectRow(
    String label,
    String value,
  ) {
    final row = find.ancestor(
      of: find.text(label),
      matching: find.byType(Row),
    );

    expect(
      find.descendant(
        of: row,
        matching: find.text(value),
      ),
      findsOneWidget,
    );
  }

  // Open discount dialog.

  Future<void> openDiscountDialog(
    WidgetTester tester,
  ) async {
    final l10n = localizations(tester);

    await tester.ensureVisible(
      find.text(l10n.cartEditDiscount),
    );

    await tester.tap(
      find.text(l10n.cartEditDiscount),
    );

    await tester.pumpAndSettle();

    expect(
      find.byType(AlertDialog),
      findsOneWidget,
    );
  }

  // Select discount type.

  Future<void> selectDiscount(
    WidgetTester tester,
    DiscountType type,
  ) async {
    final l10n = localizations(tester);

    final label = switch (type) {
      DiscountType.none => l10n.cartNoDiscount,
      DiscountType.fixed => l10n.cartFixedDiscount,
      DiscountType.percentage =>
        l10n.cartPercentageDiscount,
    };

    await tester.tap(
      find.byType(
        DropdownButtonFormField<DiscountType>,
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(
      find.text(label).last,
    );

    await tester.pumpAndSettle();
  }

  // Enter discount value.

  Future<void> enterDiscount(
    WidgetTester tester,
    String value,
  ) async {
    await tester.enterText(
      find.byType(TextField),
      value,
    );

    await tester.pump();
  }

  // Confirm discount.

  Future<void> confirmDiscount(
    WidgetTester tester,
  ) async {
    await tester.tap(
      find.byType(FilledButton),
    );

    await tester.pumpAndSettle();
  }

  group('CartSummary - Totals', () {
    // 1. Display all cart totals.

    testWidgets(
      'displays product count quantity and monetary totals',
      (tester) async {
        await pumpSummary(tester);

        final l10n = localizations(tester);

        expect(
          find.text(l10n.cartSummary),
          findsOneWidget,
        );

        expectRow(
          l10n.productResults,
          '3',
        );

        expectRow(
          l10n.cartTotalQuantity,
          '7',
        );

        expectRow(
          l10n.cartSubtotal,
          money(15000),
        );

        expectRow(
          l10n.cartDiscount,
          '-${money(2500)}',
        );

        expectRow(
          l10n.cartGrandTotal,
          money(12500),
        );

        expect(
          find.byIcon(Icons.receipt_long_outlined),
          findsOneWidget,
        );
      },
    );

    // 2. Cart without discount.

    testWidgets(
      'displays zero discount without negative sign',
      (tester) async {
        await pumpSummary(
          tester,
          totals: totalsWithoutDiscount,
        );

        final l10n = localizations(tester);

        expectRow(
          l10n.cartDiscount,
          money(0),
        );

        expect(
          find.text('-${money(0)}'),
          findsNothing,
        );

        expectRow(
          l10n.cartGrandTotal,
          money(15000),
        );
      },
    );

    // 3. Empty cart.

    testWidgets(
      'displays zero totals for empty cart',
      (tester) async {
        await pumpSummary(
          tester,
          totals: const CartTotals.empty(),
        );

        final l10n = localizations(tester);

        expectRow(
          l10n.productResults,
          '0',
        );

        expectRow(
          l10n.cartTotalQuantity,
          '0',
        );

        expectRow(
          l10n.cartSubtotal,
          money(0),
        );

        expectRow(
          l10n.cartDiscount,
          money(0),
        );

        expectRow(
          l10n.cartGrandTotal,
          money(0),
        );

        expect(
          find.text(l10n.cartTotalsUnavailable),
          findsNothing,
        );
      },
    );

    // 4. Unavailable totals.

    testWidgets(
      'displays placeholders when totals are unavailable',
      (tester) async {
        await pumpSummary(
          tester,
          totals: null,
        );

        final l10n = localizations(tester);

        expect(
          find.text('—'),
          findsNWidgets(5),
        );

        expect(
          find.text(l10n.cartTotalsUnavailable),
          findsOneWidget,
        );
      },
    );

    // 5. Arabic localization.

    testWidgets(
      'formats Arabic totals with RTL direction',
      (tester) async {
        await pumpSummary(
          tester,
          locale: const Locale('ar'),
        );

        final l10n = localizations(tester);

        final numbers =
            NumberFormat.decimalPattern(
          l10n.localeName,
        );

        expectRow(
          l10n.productResults,
          numbers.format(3),
        );

        expectRow(
          l10n.cartTotalQuantity,
          numbers.format(7),
        );

        expectRow(
          l10n.cartGrandTotal,
          money(
            12500,
            locale: l10n.localeName,
          ),
        );

        expect(
          Directionality.of(
            tester.element(
              find.byType(CartSummary),
            ),
          ),
          TextDirection.rtl,
        );
      },
    );

    // 6. Currency formatting.

    testWidgets(
      'formats totals using supplied currency code',
      (tester) async {
        await pumpSummary(
          tester,
          currencyCode: 'EUR',
        );

        final l10n = localizations(tester);

        expectRow(
          l10n.cartSubtotal,
          money(
            15000,
            currency: 'EUR',
          ),
        );

        expectRow(
          l10n.cartGrandTotal,
          money(
            12500,
            currency: 'EUR',
          ),
        );
      },
    );

    // 7. Dark theme.

    testWidgets(
      'displays cart summary in dark theme',
      (tester) async {
        await pumpSummary(
          tester,
          brightness: Brightness.dark,
        );

        final l10n = localizations(tester);

        final context = tester.element(
          find.byType(CartSummary),
        );

        final colors = Theme.of(context).colorScheme;

        final label = tester.widget<Text>(
          find.text(l10n.cartGrandTotal),
        );

        expect(
          Theme.of(context).brightness,
          Brightness.dark,
        );

        expect(
          label.style?.color,
          colors.onPrimaryContainer,
        );

        expectRow(
          l10n.cartGrandTotal,
          money(12500),
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    // 8. Read-only mode.

    testWidgets(
      'hides edit discount button in read-only mode',
      (tester) async {
        await pumpSummary(tester);

        final l10n = localizations(tester);

        expect(
          find.text(l10n.cartEditDiscount),
          findsNothing,
        );
      },
    );
  });

  group('CartSummary - Discount dialog', () {
    // 9. Open discount dialog.

    testWidgets(
      'opens discount dialog with no discount selected',
      (tester) async {
        await pumpSummary(
          tester,
          onDiscountChanged: (_) {},
        );

        final l10n = localizations(tester);

        await openDiscountDialog(tester);

        expect(
          find.text(l10n.cartNoDiscount),
          findsOneWidget,
        );

        expect(
          find.byType(
            DropdownButtonFormField<DiscountType>,
          ),
          findsOneWidget,
        );

        expect(
          find.byType(TextField),
          findsNothing,
        );
      },
    );

    // 10. Fixed discount.

    testWidgets(
      'returns fixed discount in minor currency units',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          onDiscountChanged: (value) {
            result = value;
          },
        );

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.fixed,
        );

        await enterDiscount(
          tester,
          '12.50',
        );

        await confirmDiscount(tester);

        expect(
          result,
          DiscountModel.fixed(1250),
        );

        expect(
          find.byType(AlertDialog),
          findsNothing,
        );
      },
    );

    // 11. Percentage discount.

    testWidgets(
      'returns percentage discount in basis points',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          onDiscountChanged: (value) {
            result = value;
          },
        );

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.percentage,
        );

        await enterDiscount(
          tester,
          '15.75',
        );

        await confirmDiscount(tester);

        expect(
          result,
          DiscountModel.percentage(1575),
        );
      },
    );

    // 12. Arabic digits and Arabic decimal separator.

    testWidgets(
      'accepts Arabic digits in discount input',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          locale: const Locale('ar'),
          onDiscountChanged: (value) {
            result = value;
          },
        );

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.fixed,
        );

        await enterDiscount(
          tester,
          '١٢٫٥٠',
        );

        await confirmDiscount(tester);

        expect(
          result,
          DiscountModel.fixed(1250),
        );
      },
    );

    // 13. Persian digits and comma separator.

    testWidgets(
      'accepts Eastern Arabic digits and decimal comma',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          onDiscountChanged: (value) {
            result = value;
          },
        );

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.fixed,
        );

        await enterDiscount(
          tester,
          '۱۲,۵۰',
        );

        await confirmDiscount(tester);

        expect(
          result,
          DiscountModel.fixed(1250),
        );
      },
    );

    // 14-16. Invalid fixed discount inputs.

    final invalidValues = <String, String>{
      'empty discount': '',
      'negative discount': '-10',
      'more than two decimal places': '12.345',
    };

    for (final entry in invalidValues.entries) {
      testWidgets(
        'rejects ${entry.key}',
        (tester) async {
          DiscountModel? result;

          await pumpSummary(
            tester,
            onDiscountChanged: (value) {
              result = value;
            },
          );

          final l10n = localizations(tester);

          await openDiscountDialog(tester);

          await selectDiscount(
            tester,
            DiscountType.fixed,
          );

          await enterDiscount(
            tester,
            entry.value,
          );

          await confirmDiscount(tester);

          expect(result, isNull);

          expect(
            find.text(l10n.cartInvalidDiscount),
            findsOneWidget,
          );

          expect(
            find.byType(AlertDialog),
            findsOneWidget,
          );
        },
      );
    }

    // 17. Percentage above 100.

    testWidgets(
      'rejects percentage greater than one hundred',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          onDiscountChanged: (value) {
            result = value;
          },
        );

        final l10n = localizations(tester);

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.percentage,
        );

        await enterDiscount(
          tester,
          '100.01',
        );

        await confirmDiscount(tester);

        expect(result, isNull);

        expect(
          find.text(l10n.cartInvalidDiscount),
          findsOneWidget,
        );
      },
    );

    // 18. Amount exceeding supported monetary limit.

    testWidgets(
      'rejects excessively large fixed discount',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          onDiscountChanged: (value) {
            result = value;
          },
        );

        final l10n = localizations(tester);

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.fixed,
        );

        await enterDiscount(
          tester,
          '90071992547410.00',
        );

        await confirmDiscount(tester);

        expect(result, isNull);

        expect(
          find.text(l10n.cartInvalidDiscount),
          findsOneWidget,
        );
      },
    );

    // 19. Existing discount value.

    testWidgets(
      'prefills previously saved fixed discount',
      (tester) async {
        await pumpSummary(
          tester,
          discount: DiscountModel.fixed(1250),
          onDiscountChanged: (_) {},
        );

        await openDiscountDialog(tester);

        final field = tester.widget<TextField>(
          find.byType(TextField),
        );

        expect(
          field.controller?.text,
          '12.50',
        );
      },
    );

    // 20. Remove existing discount.

    testWidgets(
      'removes discount when none is selected',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          discount: DiscountModel.fixed(2500),
          onDiscountChanged: (value) {
            result = value;
          },
        );

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.none,
        );

        expect(
          find.byType(TextField),
          findsNothing,
        );

        await confirmDiscount(tester);

        expect(
          result,
          const DiscountModel.none(),
        );
      },
    );

    // 21. Cancel discount editing.

    testWidgets(
      'does not change discount when dialog is cancelled',
      (tester) async {
        int callbackCount = 0;

        await pumpSummary(
          tester,
          discount: DiscountModel.fixed(2500),
          onDiscountChanged: (_) {
            callbackCount++;
          },
        );

        final l10n = localizations(tester);

        await openDiscountDialog(tester);

        await enterDiscount(
          tester,
          '30.00',
        );

        await tester.tap(
          find.text(l10n.cancel),
        );

        await tester.pumpAndSettle();

        expect(callbackCount, 0);

        expect(
          find.byType(AlertDialog),
          findsNothing,
        );
      },
    );

    // 22. Clear validation error.

    testWidgets(
      'clears validation error when input is corrected',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          onDiscountChanged: (value) {
            result = value;
          },
        );

        final l10n = localizations(tester);

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.fixed,
        );

        await enterDiscount(
          tester,
          '-20',
        );

        await confirmDiscount(tester);

        expect(
          find.text(l10n.cartInvalidDiscount),
          findsOneWidget,
        );

        await enterDiscount(
          tester,
          '20',
        );

        await tester.pumpAndSettle();

        expect(
          find.text(l10n.cartInvalidDiscount),
          findsNothing,
        );

        await confirmDiscount(tester);

        expect(
          result,
          DiscountModel.fixed(2000),
        );
      },
    );

    // 23. Maximum valid percentage.

    testWidgets(
      'accepts exactly one hundred percent discount',
      (tester) async {
        DiscountModel? result;

        await pumpSummary(
          tester,
          onDiscountChanged: (value) {
            result = value;
          },
        );

        await openDiscountDialog(tester);

        await selectDiscount(
          tester,
          DiscountType.percentage,
        );

        await enterDiscount(
          tester,
          '100',
        );

        await confirmDiscount(tester);

        expect(
          result,
          DiscountModel.percentage(10000),
        );
      },
    );
  });
}