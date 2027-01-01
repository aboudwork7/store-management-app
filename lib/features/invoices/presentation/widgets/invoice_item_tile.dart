import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/invoice_item_model.dart';

class InvoiceItemTile extends StatelessWidget {
  final InvoiceItemModel item;

  final String currencyCode;

  const InvoiceItemTile({
    super.key,

    required this.item,

    this.currencyCode = 'USD',
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final currency = NumberFormat.simpleCurrency(
      name: currencyCode,

      locale: l10n.localeName,
    );

    final numbers = NumberFormat.decimalPattern(
      l10n.localeName,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 10),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            // Product information

            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      colors.secondaryContainer,

                  child: Icon(
                    Icons.inventory_2_outlined,

                    color: colors.onSecondaryContainer,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    item.productName,

                    style: theme.textTheme.titleMedium
                        ?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Unit price and quantity

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        l10n.cartUnitPrice,

                        style: theme.textTheme.bodySmall,
                      ),

                      const SizedBox(height: 4),

                      Text(
                        currency.format(
                          item.unitPrice,
                        ),

                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        l10n.cartQuantity,

                        style: theme.textTheme.bodySmall,
                      ),

                      const SizedBox(height: 4),

                      Text(
                        numbers.format(
                          item.quantity,
                        ),

                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 24),

            // Line total

            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.cartLineTotal,
                  ),
                ),

                Flexible(
                  child: Text(
                    currency.format(
                      item.lineTotal,
                    ),

                    textAlign: TextAlign.end,

                    style: theme.textTheme.titleMedium
                        ?.copyWith(
                          color: colors.primary,

                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}