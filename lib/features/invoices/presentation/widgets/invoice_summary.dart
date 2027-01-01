import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/invoice_model.dart';

class InvoiceSummary extends StatelessWidget {
  final InvoiceModel invoice;

  const InvoiceSummary({
    super.key,

    required this.invoice,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final currency = NumberFormat.simpleCurrency(
      name: invoice.currencyCode,

      locale: l10n.localeName,
    );

    final numbers = NumberFormat.decimalPattern(
      l10n.localeName,
    );

    String money(int amountMinor) {
      return currency.format(
        amountMinor / 100,
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            // Summary title

            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,

                  color: colors.primary,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    l10n.invoiceSummary,

                    style: theme.textTheme.titleLarge
                        ?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Product count

            _InvoiceSummaryRow(
              label: l10n.productResults,

              value: numbers.format(
                invoice.totalProducts,
              ),
            ),

            const SizedBox(height: 12),

            // Total quantity

            _InvoiceSummaryRow(
              label: l10n.cartTotalQuantity,

              value: numbers.format(
                invoice.totalQuantity,
              ),
            ),

            const Divider(height: 28),

            // Subtotal

            _InvoiceSummaryRow(
              label: l10n.cartSubtotal,

              value: money(
                invoice.subtotalMinor,
              ),
            ),

            const SizedBox(height: 12),

            // Discount

            _InvoiceSummaryRow(
              label: l10n.cartDiscount,

              value: money(
                -invoice.discountMinor,
              ),

              valueColor: invoice.discountMinor > 0
                  ? colors.error
                  : null,
            ),

            const Divider(height: 28),

            // Grand total

            Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: colors.primaryContainer,

                borderRadius:
                    BorderRadius.circular(14),
              ),

              child: _InvoiceSummaryRow(
                label: l10n.cartGrandTotal,

                value: money(
                  invoice.totalMinor,
                ),

                labelColor:
                    colors.onPrimaryContainer,

                valueColor:
                    colors.onPrimaryContainer,

                isTotal: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Summary row

class _InvoiceSummaryRow extends StatelessWidget {
  final String label;

  final String value;

  final Color? labelColor;

  final Color? valueColor;

  final bool isTotal;

  const _InvoiceSummaryRow({
    required this.label,

    required this.value,

    this.labelColor,

    this.valueColor,

    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            label,

            style: theme.textTheme.bodyLarge?.copyWith(
              color: labelColor,

              fontWeight: isTotal
                  ? FontWeight.bold
                  : FontWeight.normal,
            ),
          ),
        ),

        const SizedBox(width: 12),

        Flexible(
          child: Text(
            value,

            textAlign: TextAlign.end,

            style: (
              isTotal
                  ? theme.textTheme.headlineSmall
                  : theme.textTheme.titleMedium
            )?.copyWith(
              color: valueColor,

              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}