import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat, DateFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/invoice_model.dart';

// Shared invoice status label

String invoiceStatusLabel(
  AppLocalizations l10n,
  InvoiceStatus status,
) {
  return switch (status) {
    InvoiceStatus.draft =>
      l10n.invoiceDraft,

    InvoiceStatus.approved =>
      l10n.invoiceApproved,

    InvoiceStatus.cancelled =>
      l10n.invoiceCancelled,
  };
}

// Invoice status badge

class InvoiceStatusBadge extends StatelessWidget {
  final InvoiceStatus status;

  const InvoiceStatusBadge({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final backgroundColor = switch (status) {
      InvoiceStatus.draft =>
        colors.tertiaryContainer,

      InvoiceStatus.approved =>
        colors.primaryContainer,

      InvoiceStatus.cancelled =>
        colors.errorContainer,
    };

    final textColor = switch (status) {
      InvoiceStatus.draft =>
        colors.onTertiaryContainer,

      InvoiceStatus.approved =>
        colors.onPrimaryContainer,

      InvoiceStatus.cancelled =>
        colors.onErrorContainer,
    };

    final icon = switch (status) {
      InvoiceStatus.draft =>
        Icons.pending_outlined,

      InvoiceStatus.approved =>
        Icons.check_circle_outline,

      InvoiceStatus.cancelled =>
        Icons.cancel_outlined,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),

      decoration: BoxDecoration(
        color: backgroundColor,

        borderRadius: BorderRadius.circular(20),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            icon,
            size: 16,
            color: textColor,
          ),

          const SizedBox(width: 6),

          Text(
            invoiceStatusLabel(
              l10n,
              status,
            ),

            style: TextStyle(
              color: textColor,

              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// Invoice card

class InvoiceCard extends StatelessWidget {
  final InvoiceModel invoice;

  final VoidCallback onTap;

  const InvoiceCard({
    super.key,
    required this.invoice,
    required this.onTap,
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

    final date = DateFormat.yMMMd(
      l10n.localeName,
    ).add_jm().format(
      invoice.createdAt.toLocal(),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,

            children: [
              // Invoice header

              Row(
                children: [
                  Container(
                    width: 50,

                    height: 50,

                    decoration: BoxDecoration(
                      color: colors.primaryContainer,

                      borderRadius:
                          BorderRadius.circular(14),
                    ),

                    child: Icon(
                      Icons.receipt_long_outlined,

                      color: colors.onPrimaryContainer,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        Text(
                          l10n.invoiceNumber,

                          style: theme.textTheme.bodySmall,
                        ),

                        const SizedBox(height: 4),

                        Text(
                          invoice.invoiceNumber,

                          textDirection: TextDirection.ltr,

                          style: theme.textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ),

                  const Icon(Icons.chevron_right),
                ],
              ),

              const SizedBox(height: 12),

              // Invoice status

              Align(
                alignment:
                    AlignmentDirectional.centerStart,

                child: InvoiceStatusBadge(
                  status: invoice.status,
                ),
              ),

              const SizedBox(height: 16),

              // Customer

              Row(
                children: [
                  Icon(
                    Icons.person_outline,

                    color: colors.onSurfaceVariant,

                    size: 20,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      invoice.customerName,

                      maxLines: 2,

                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Invoice date

              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,

                    color: colors.onSurfaceVariant,

                    size: 18,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      date,

                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Source cart

              Text(
                '${l10n.invoiceSourceCart}: '
                '#${invoice.sourceCartId}',

                style: theme.textTheme.bodySmall
                    ?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),

              const Divider(height: 28),

              // Products and quantity

              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        Text(
                          l10n.productResults,

                          style: theme.textTheme.bodySmall,
                        ),

                        const SizedBox(height: 4),

                        Text(
                          numbers.format(
                            invoice.totalProducts,
                          ),

                          style: theme.textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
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
                          l10n.cartTotalQuantity,

                          style: theme.textTheme.bodySmall,
                        ),

                        const SizedBox(height: 4),

                        Text(
                          numbers.format(
                            invoice.totalQuantity,
                          ),

                          style: theme.textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Invoice total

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
                      ),
                    ),

                    const SizedBox(width: 8),

                    Flexible(
                      child: Text(
                        currency.format(invoice.total),

                        textAlign: TextAlign.end,

                        style: theme.textTheme.titleLarge
                            ?.copyWith(
                              color: colors.primary,

                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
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