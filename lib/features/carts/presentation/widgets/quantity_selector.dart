import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

class QuantitySelector extends StatelessWidget {
  final int quantity;
  final int? maxQuantity;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const QuantitySelector({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.maxQuantity,
    this.enabled = true,
  });

  bool get canDecrease =>
      enabled && quantity > 1;

  bool get canIncrease =>
      enabled &&
      (maxQuantity == null ||
          quantity < maxQuantity!);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final numberFormat = NumberFormat.decimalPattern(
      l10n.localeName,
    );

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),

        border: Border.all(
          color: colors.outlineVariant,
        ),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          IconButton(
            tooltip: l10n.cartDecreaseQuantity,

            onPressed: canDecrease
                ? () => onChanged(quantity - 1)
                : null,

            icon: const Icon(Icons.remove),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
            ),

            child: Text(
              numberFormat.format(quantity),

              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),

          IconButton(
            tooltip: l10n.cartIncreaseQuantity,

            onPressed: canIncrease
                ? () => onChanged(quantity + 1)
                : null,

            color: colors.primary,

            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}