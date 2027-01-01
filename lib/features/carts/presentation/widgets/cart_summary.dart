import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/cart_item_model.dart';
import '../../data/models/discount_model.dart';
import '../../domain/cart_totals.dart';

class CartSummary extends StatelessWidget {
  final CartTotals? totals;
  final String currencyCode;
  final DiscountModel discount;

  final ValueChanged<DiscountModel>? onDiscountChanged;

  const CartSummary({
    super.key,
    required this.totals,
    this.currencyCode = 'USD',
    this.discount = const DiscountModel.none(),
    this.onDiscountChanged,
  });

  Future<void> _editDiscount(
    BuildContext context,
  ) async {
    final result = await showDialog<DiscountModel>(
      context: context,

      builder: (_) => _DiscountDialog(
        discount: discount,
        currencyCode: currencyCode,
      ),
    );

    if (!context.mounted) return;

    if (result != null) {
      onDiscountChanged?.call(result);
    }
  }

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

    String money(int? amountMinor) {
      if (amountMinor == null) return '—';

      return currency.format(amountMinor / 100);
    }

    String number(int? value) {
      if (value == null) return '—';

      return numbers.format(value);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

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
                    l10n.cartSummary,

                    style: theme.textTheme.titleLarge
                        ?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            _SummaryRow(
              label: l10n.productResults,
              value: number(totals?.totalProducts),
            ),

            const SizedBox(height: 12),

            _SummaryRow(
              label: l10n.cartTotalQuantity,
              value: number(totals?.totalQuantity),
            ),

            const Divider(height: 28),

            // Subtotal

            _SummaryRow(
              label: l10n.cartSubtotal,
              value: money(totals?.subtotalMinor),
            ),

            const SizedBox(height: 12),

            // Discount

            _SummaryRow(
              label: l10n.cartDiscount,

              value: totals == null
                  ? '—'
                  : totals!.discountMinor > 0
                      ? '-${money(totals!.discountMinor)}'
                      : money(0),

              valueColor: colors.error,
            ),

            if (onDiscountChanged != null) ...[
              const SizedBox(height: 8),

              Align(
                alignment: AlignmentDirectional.centerStart,

                child: TextButton.icon(
                  onPressed: () => _editDiscount(context),

                  icon: const Icon(
                    Icons.percent,
                    size: 18,
                  ),

                  label: Text(l10n.cartEditDiscount),
                ),
              ),
            ],

            const Divider(height: 28),

            // Final total

            Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),

              child: _SummaryRow(
                label: l10n.cartGrandTotal,
                value: money(totals?.totalMinor),

                valueColor: colors.onPrimaryContainer,
                labelColor: colors.onPrimaryContainer,

                isTotal: true,
              ),
            ),

            if (totals == null) ...[
              const SizedBox(height: 12),

              Text(
                l10n.cartTotalsUnavailable,

                style: theme.textTheme.bodySmall
                    ?.copyWith(
                      color: colors.error,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Summary row

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  final Color? labelColor;
  final Color? valueColor;

  final bool isTotal;

  const _SummaryRow({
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

// Discount dialog

class _DiscountDialog extends StatefulWidget {
  final DiscountModel discount;
  final String currencyCode;

  const _DiscountDialog({
    required this.discount,
    required this.currencyCode,
  });

  @override
  State<_DiscountDialog> createState() =>
      _DiscountDialogState();
}

class _DiscountDialogState extends State<_DiscountDialog> {
  late DiscountType _selectedType;
  late TextEditingController _controller;

  String? _errorText;

  @override
  void initState() {
    super.initState();

    _selectedType = widget.discount.type;

    final value = widget.discount.value;

    final whole = value ~/ 100;
    final fraction = value % 100;

    _controller = TextEditingController(
      text: _selectedType == DiscountType.none
          ? ''
          : '$whole.${fraction.toString().padLeft(2, '0')}',
    );
  }

  // Convert decimal input to integer minor units

  int? _parseValue(String input) {
    final normalized = StringBuffer();

    for (final code in input.trim().codeUnits) {
      // Arabic digits

      if (code >= 0x0660 && code <= 0x0669) {
        normalized.write(code - 0x0660);
      }

      // Eastern Arabic / Persian digits

      else if (code >= 0x06F0 && code <= 0x06F9) {
        normalized.write(code - 0x06F0);
      }

      // Arabic or comma decimal separator

      else if (code == 0x066B || code == 44) {
        normalized.write('.');
      } else {
        normalized.writeCharCode(code);
      }
    }

    final text = normalized.toString();

    final pattern = RegExp(
      r'^\d+(?:\.\d{1,2})?$',
    );

    if (!pattern.hasMatch(text)) return null;

    final parts = text.split('.');

    final whole = int.tryParse(parts.first);

    if (whole == null ||
        whole > CartItemModel.maxMinorAmount ~/ 100) {
      return null;
    }

    final fraction = parts.length == 2
        ? int.parse(parts[1].padRight(2, '0'))
        : 0;

    final value = whole * 100 + fraction;

    if (value > CartItemModel.maxMinorAmount) {
      return null;
    }

    return value;
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);

    if (_selectedType == DiscountType.none) {
      Navigator.pop(
        context,
        const DiscountModel.none(),
      );

      return;
    }

    final value = _parseValue(_controller.text);

    if (value == null) {
      setState(() {
        _errorText = l10n.cartInvalidDiscount;
      });

      return;
    }

    try {
      final DiscountModel discount;

      switch (_selectedType) {
        case DiscountType.none:
          discount = const DiscountModel.none();

        case DiscountType.fixed:
          discount = DiscountModel.fixed(value);

        case DiscountType.percentage:
          if (value > 10000) {
            setState(() {
              _errorText = l10n.cartInvalidDiscount;
            });

            return;
          }

          discount = DiscountModel.percentage(value);
      }

      Navigator.pop(context, discount);
    } on ArgumentError {
      setState(() {
        _errorText = l10n.cartInvalidDiscount;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(l10n.cartEditDiscount),

      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            DropdownButtonFormField<DiscountType>(
              initialValue: _selectedType,
              isExpanded: true,

              decoration: InputDecoration(
                labelText: l10n.cartDiscount,

                border: const OutlineInputBorder(),
              ),

              items: [
                DropdownMenuItem(
                  value: DiscountType.none,

                  child: Text(l10n.cartNoDiscount),
                ),

                DropdownMenuItem(
                  value: DiscountType.fixed,

                  child: Text(l10n.cartFixedDiscount),
                ),

                DropdownMenuItem(
                  value: DiscountType.percentage,

                  child: Text(
                    l10n.cartPercentageDiscount,
                  ),
                ),
              ],

              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _selectedType = value;
                  _controller.clear();
                  _errorText = null;
                });
              },
            ),

            if (_selectedType != DiscountType.none) ...[
              const SizedBox(height: 16),

              TextField(
                controller: _controller,

                keyboardType:
                    const TextInputType.numberWithOptions(
                      decimal: true,
                    ),

                textDirection: TextDirection.ltr,

                decoration: InputDecoration(
                  labelText:
                      _selectedType == DiscountType.fixed
                          ? l10n.cartFixedDiscount
                          : l10n.cartPercentageDiscount,

                  suffixText:
                      _selectedType ==
                              DiscountType.percentage
                          ? '%'
                          : widget.currencyCode,

                  errorText: _errorText,

                  border: const OutlineInputBorder(),
                ),

                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() {
                      _errorText = null;
                    });
                  }
                },

                onSubmitted: (_) => _submit(),
              ),
            ],
          ],
        ),
      ),

      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),

          child: Text(l10n.cancel),
        ),

        FilledButton(
          onPressed: _submit,

          child: Text(l10n.confirm),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }
}