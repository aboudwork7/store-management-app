import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat, DateFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/cart_model.dart';
import '../../data/models/cart_draft_model.dart';

import '../../domain/cart_calculator.dart';
import '../../domain/cart_totals.dart';

class CartCard extends StatelessWidget {
  final CartModel? remoteCart;
  final CartDraftModel? localDraft;

  final VoidCallback onTap;
  final VoidCallback? onDelete;

  final bool isDeleting;

  const CartCard.remote({
    super.key,
    required CartModel cart,
    required this.onTap,
  })  : remoteCart = cart,
        localDraft = null,
        onDelete = null,
        isDeleting = false;

  const CartCard.draft({
    super.key,
    required CartDraftModel cart,
    required this.onTap,
    this.onDelete,
    this.isDeleting = false,
  })  : localDraft = cart,
        remoteCart = null;

  CartTotals? _calculateDraftTotals(
    CartDraftModel draft,
  ) {
    try {
      return CartCalculator.calculateDraft(draft);
    } on CartCalculationException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final draft = localDraft;
    final remote = remoteCart;

    final isLocal = draft != null;

    final isInvoiced = draft?.isInvoiced ?? false;

    final cartId = draft?.id ?? remote?.id;

    final currencyCode =
        draft?.currencyCode ??
        remote?.currencyCode ??
        'USD';

    final draftTotals = draft == null
        ? null
        : _calculateDraftTotals(draft);

    final totalProducts =
        draft?.items.length ??
        remote?.totalProducts ??
        0;

    final totalQuantity =
        draftTotals?.totalQuantity ??
        remote?.totalQuantity;

    final totalMinor =
        draftTotals?.totalMinor ??
        remote?.discountedTotalMinor;

    final currency = NumberFormat.simpleCurrency(
      name: currencyCode,
      locale: l10n.localeName,
    );

    final numbers = NumberFormat.decimalPattern(
      l10n.localeName,
    );

    final customer = isLocal
        ? draft.customerName
        : '${l10n.cartCustomerId}: ${remote!.userId}';

    final statusLabel = isInvoiced
        ? l10n.cartInvoiced
        : isLocal
            ? l10n.cartDraft
            : l10n.cartRemote;

    final statusColor = isInvoiced
        ? colors.primaryContainer
        : isLocal
            ? colors.tertiaryContainer
            : colors.secondaryContainer;

    final statusTextColor = isInvoiced
        ? colors.onPrimaryContainer
        : isLocal
            ? colors.onTertiaryContainer
            : colors.onSecondaryContainer;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: isDeleting ? null : onTap,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,

            children: [
              // Cart header

              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,

                    decoration: BoxDecoration(
                      color: colors.primaryContainer,

                      borderRadius:
                          BorderRadius.circular(14),
                    ),

                    child: Icon(
                      isInvoiced
                          ? Icons.receipt_long_outlined
                          : Icons.shopping_cart_outlined,

                      color: colors.onPrimaryContainer,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Text(
                      cartId == null
                          ? l10n.cartCreate
                          : '${l10n.cartNumber} #$cartId',

                      style: theme.textTheme.titleMedium
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),

                  if (onDelete != null &&
                      isLocal &&
                      !isInvoiced)
                    if (isDeleting)
                      const SizedBox(
                        width: 22,
                        height: 22,

                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    else
                      IconButton(
                        tooltip: l10n.delete,

                        onPressed: onDelete,

                        color: colors.error,

                        icon: const Icon(
                          Icons.delete_outline,
                        ),
                      ),
                ],
              ),

              const SizedBox(height: 12),

              // Cart status

              Align(
                alignment:
                    AlignmentDirectional.centerStart,

                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),

                  decoration: BoxDecoration(
                    color: statusColor,

                    borderRadius:
                        BorderRadius.circular(20),
                  ),

                  child: Text(
                    statusLabel,

                    style: theme.textTheme.labelMedium
                        ?.copyWith(
                          color: statusTextColor,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Customer

              Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      customer.isEmpty
                          ? l10n.noData
                          : customer,

                      maxLines: 2,

                      overflow: TextOverflow.ellipsis,

                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),

              // Updated date

              if (draft != null) ...[
                const SizedBox(height: 8),

                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: Text(
                        '${l10n.cartUpdatedAt}: '
                        '${DateFormat.yMMMd(
                          l10n.localeName,
                        ).add_jm().format(
                          draft.updatedAt.toLocal(),
                        )}',

                        style: theme.textTheme.bodySmall
                            ?.copyWith(
                              color:
                                  colors.onSurfaceVariant,
                            ),
                      ),
                    ),
                  ],
                ),
              ],

              const Divider(height: 28),

              // Products and quantities

              Row(
                children: [
                  Expanded(
                    child: _CartMetric(
                      label: l10n.productResults,

                      value: numbers.format(
                        totalProducts,
                      ),
                    ),
                  ),

                  Expanded(
                    child: _CartMetric(
                      label: l10n.cartTotalQuantity,

                      value: totalQuantity == null
                          ? '—'
                          : numbers.format(
                              totalQuantity,
                            ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Grand total

              Container(
                padding: const EdgeInsets.all(14),

                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,

                  borderRadius:
                      BorderRadius.circular(12),
                ),

                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.cartGrandTotal,

                        style:
                            theme.textTheme.bodyMedium,
                      ),
                    ),

                    const SizedBox(width: 8),

                    Flexible(
                      child: Text(
                        totalMinor == null
                            ? '—'
                            : currency.format(
                                totalMinor / 100,
                              ),

                        textAlign: TextAlign.end,

                        style: theme.textTheme.titleLarge
                            ?.copyWith(
                              color: colors.primary,

                              fontWeight:
                                  FontWeight.bold,
                            ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartMetric extends StatelessWidget {
  final String label;
  final String value;

  const _CartMetric({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          label,

          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          value,

          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}