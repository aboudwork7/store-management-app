import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/cart_item_model.dart';

import 'quantity_selector.dart';

class CartItemTile extends StatelessWidget {
  final CartItemModel item;
  final String currencyCode;
  final int? availableStock;

  final ValueChanged<int>? onQuantityChanged;
  final VoidCallback? onRemove;

  const CartItemTile({
    super.key,
    required this.item,
    this.currencyCode = 'USD',
    this.availableStock,
    this.onQuantityChanged,
    this.onRemove,
  });

  bool get hasInsufficientStock =>
      availableStock != null &&
      item.quantity > availableStock!;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final currency = NumberFormat.simpleCurrency(
      name: currencyCode,
      locale: l10n.localeName,
    );

    final numberFormat = NumberFormat.decimalPattern(
      l10n.localeName,
    );

    String formatMoney(int amountMinor) {
      return currency.format(amountMinor / 100);
    }

    final hasRemoteDiscount =
        item.displayDiscountedTotalMinor <
        item.displayTotalMinor;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      child: Padding(
        padding: const EdgeInsets.all(12),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            // Product information

            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                _ProductImage(
                  thumbnail: item.thumbnail,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        item.productName,

                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,

                        style: theme.textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        '${l10n.cartUnitPrice}: '
                        '${formatMoney(item.unitPriceMinor)}',

                        style: theme.textTheme.bodyMedium
                            ?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),

                      if (availableStock != null) ...[
                        const SizedBox(height: 4),

                        Text(
                          '${l10n.productStock}: '
                          '${numberFormat.format(availableStock)}',

                          style: theme.textTheme.bodySmall
                              ?.copyWith(
                                color: hasInsufficientStock
                                    ? colors.error
                                    : colors.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (onRemove != null)
                  IconButton(
                    tooltip: l10n.delete,

                    onPressed: onRemove,

                    color: colors.error,

                    icon: const Icon(
                      Icons.delete_outline,
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            const Divider(),

            const SizedBox(height: 8),

            // Quantity and total

            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment:
                  WrapCrossAlignment.center,

              spacing: 16,
              runSpacing: 12,

              children: [
                if (onQuantityChanged != null)
                  QuantitySelector(
                    quantity: item.quantity,

                    maxQuantity: availableStock ??
                        CartItemModel.maxMinorAmount,

                    onChanged: onQuantityChanged!,
                  )
                else
                  Text(
                    '${l10n.cartQuantity}: '
                    '${numberFormat.format(item.quantity)}',

                    style: theme.textTheme.bodyLarge,
                  ),

                Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      l10n.cartLineTotal,

                      style: theme.textTheme.bodySmall
                          ?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      formatMoney(item.displayTotalMinor),

                      style: theme.textTheme.titleMedium
                          ?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                    ),

                    if (hasRemoteDiscount) ...[
                      const SizedBox(height: 4),

                      Text(
                        '${l10n.cartDiscountedLineTotal}: '
                        '${formatMoney(
                          item.displayDiscountedTotalMinor,
                        )}',

                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ],
                ),
              ],
            ),

            // Stock warning

            if (hasInsufficientStock) ...[
              const SizedBox(height: 12),

              Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: colors.error,
                    size: 18,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      l10n.cartInsufficientStock,

                      style: theme.textTheme.bodySmall
                          ?.copyWith(
                            color: colors.error,
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  final String thumbnail;

  const _ProductImage({
    required this.thumbnail,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    Widget placeholder() {
      return ColoredBox(
        color: colors.surfaceContainerHighest,

        child: Center(
          child: Icon(
            Icons.inventory_2_outlined,
            color: colors.onSurfaceVariant,
            size: 28,
          ),
        ),
      );
    }

    return SizedBox(
      width: 76,
      height: 76,

      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),

        child: thumbnail.isEmpty
            ? placeholder()
            : Image.network(
                thumbnail,
                fit: BoxFit.cover,

                errorBuilder: (_, _, _) {
                  return placeholder();
                },
              ),
      ),
    );
  }
}