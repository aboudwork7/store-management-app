import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/dashboard_summary_model.dart';
import '../cubit/dashboard_state.dart';

class LowStockSection extends StatefulWidget {
  final List<LowStockProduct>? products;
  final DashboardStatus status;
  final VoidCallback? onRetry;
  final ValueChanged<String>? onProductTap;

  const LowStockSection({
    super.key,
    required this.products,
    required this.status,
    this.onRetry,
    this.onProductTap,
  });

  @override
  State<LowStockSection> createState() =>
      _LowStockSectionState();
}

class _LowStockSectionState
    extends State<LowStockSection> {
  bool _showAll = false;

  static const int _visibleCount = 5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final products =
        widget.products ?? const <LowStockProduct>[];

    final hasData = widget.products != null;

    final visibleProducts = _showAll
        ? products
        : products.take(_visibleCount).toList();

    final isLoading =
        widget.status == DashboardStatus.loading ||
        widget.status == DashboardStatus.initial;

    final hasError =
        widget.status == DashboardStatus.failure;

    final isInitialLoading =
        isLoading && !hasData;

    final isRefreshing =
        isLoading && hasData;

    final hasStaleData =
        hasError && hasData;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,

      color: colorScheme.surfaceContainerLow,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),

        side: BorderSide(
          color: hasError
              ? colorScheme.error.withValues(
                  alpha: 0.35,
                )
              : colorScheme.outlineVariant.withValues(
                  alpha: 0.5,
                ),
        ),
      ),

      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            // Section header.

            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: colorScheme.error,
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    l10n.lowStockProducts,

                    style: theme.textTheme.titleMedium
                        ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                if (hasData && products.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),

                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer,

                      borderRadius:
                          BorderRadius.circular(10),
                    ),

                    child: Text(
                      NumberFormat.decimalPattern(
                        Localizations.localeOf(context)
                            .toString(),
                      ).format(products.length),

                      style: theme.textTheme.labelLarge
                          ?.copyWith(
                        color:
                            colorScheme.onErrorContainer,

                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 20),

            // Initial loading.

            if (isInitialLoading)
              _buildSkeleton(context),

            // Loading error without previous data.

            if (hasError && !hasData)
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: colorScheme.error,
                      size: 36,
                    ),

                    const SizedBox(height: 12),

                    Text(
                      l10n.lowStockLoadFailed,
                      textAlign: TextAlign.center,
                    ),

                    if (widget.onRetry != null)
                      TextButton.icon(
                        onPressed: widget.onRetry,

                        icon: const Icon(
                          Icons.refresh_rounded,
                        ),

                        label: Text(l10n.retry),
                      ),
                  ],
                ),
              ),

            // Refreshing existing data.

            if (isRefreshing) ...[
              LinearProgressIndicator(
                minHeight: 3,
                color: colorScheme.primary,

                borderRadius:
                    BorderRadius.circular(8),
              ),

              const SizedBox(height: 16),
            ],

            // Previous data warning.

            if (hasStaleData) ...[
              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(12),

                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,

                  borderRadius:
                      BorderRadius.circular(12),
                ),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,

                          color: colorScheme
                              .onErrorContainer,

                          size: 20,
                        ),

                        const SizedBox(width: 8),

                        Expanded(
                          child: Text(
                            l10n.dashboardStaleData,

                            style: theme.textTheme
                                .bodyMedium
                                ?.copyWith(
                              color: colorScheme
                                  .onErrorContainer,

                              fontWeight:
                                  FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      l10n.lowStockLoadFailed,

                      style: theme.textTheme
                          .bodySmall
                          ?.copyWith(
                        color: colorScheme
                            .onErrorContainer,
                      ),
                    ),

                    if (widget.onRetry != null)
                      TextButton.icon(
                        onPressed: widget.onRetry,

                        icon: const Icon(
                          Icons.refresh_rounded,
                        ),

                        label: Text(l10n.retry),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
            ],

            // Empty state.

            if (hasData && products.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),

                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,

                        color: colorScheme.primary,
                        size: 46,
                      ),

                      const SizedBox(height: 12),

                      Text(
                        l10n.noLowStockProducts,
                        textAlign: TextAlign.center,

                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),

            // Products list.

            for (int i = 0;
                i < visibleProducts.length;
                i++) ...[
              _LowStockItem(
                key: ValueKey(
                  visibleProducts[i].recordKey,
                ),

                product: visibleProducts[i],

                onTap: widget.onProductTap == null
                    ? null
                    : () {
                        widget.onProductTap!(
                          visibleProducts[i].recordKey,
                        );
                      },
              ),

              if (i < visibleProducts.length - 1)
                Divider(
                  height: 24,

                  color: colorScheme.outlineVariant
                      .withValues(alpha: 0.5),
                ),
            ],

            // Show more or less.

            if (products.length > _visibleCount) ...[
              const SizedBox(height: 12),

              Center(
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _showAll = !_showAll;
                    });
                  },

                  icon: Icon(
                    _showAll
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                  ),

                  label: Text(
                    _showAll
                        ? l10n.showLess
                        : l10n.showMore,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Initial loading skeleton.

  Widget _buildSkeleton(
    BuildContext context,
  ) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Semantics(
      label: l10n.loading,

      child: ExcludeSemantics(
        child: Column(
          children: [
            for (int i = 0; i < 3; i++) ...[
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,

                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,

                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),

                  const SizedBox(width: 14),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,

                      children: [
                        FractionallySizedBox(
                          widthFactor: 0.85,

                          child: Container(
                            height: 16,

                            decoration: BoxDecoration(
                              color: colors
                                  .surfaceContainerHighest,

                              borderRadius:
                                  BorderRadius.circular(6),
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        FractionallySizedBox(
                          widthFactor: 0.45,

                          child: Container(
                            height: 12,

                            decoration: BoxDecoration(
                              color: colors
                                  .surfaceContainerHighest,

                              borderRadius:
                                  BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 10),

                  Container(
                    width: 38,
                    height: 32,

                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,

                      borderRadius:
                          BorderRadius.circular(8),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),
            ],

            LinearProgressIndicator(
              minHeight: 3,

              borderRadius:
                  BorderRadius.circular(8),
            ),
          ],
        ),
      ),
    );
  }
}

class _LowStockItem extends StatelessWidget {
  final LowStockProduct product;

  final VoidCallback? onTap;

  const _LowStockItem({
    super.key,
    required this.product,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toLanguageTag();

    final numberFormat =
        NumberFormat.decimalPattern(locale);

    final isOutOfStock =
        product.stock == 0;

    final stockColor = isOutOfStock
        ? colorScheme.error
        : theme.brightness == Brightness.dark
            ? Colors.orange.shade300
            : Colors.orange.shade900;

    final imageUrl = product.thumbnail;

    return InkWell(
      onTap: onTap,

      borderRadius: BorderRadius.circular(12),

      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 6,
        ),

        child: Row(
          children: [
            // Product thumbnail.

            Container(
              width: 54,
              height: 54,

              decoration: BoxDecoration(
                color:
                    colorScheme.surfaceContainerHighest,

                borderRadius:
                    BorderRadius.circular(12),
              ),

              child: ClipRRect(
                borderRadius:
                    BorderRadius.circular(12),

                child: imageUrl != null &&
                        imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.contain,
                        cacheWidth: 160,
                        cacheHeight: 160,
                        excludeFromSemantics: true,

                        errorBuilder: (
                          context,
                          error,
                          stackTrace,
                        ) {
                          return Icon(
                            Icons.broken_image_outlined,

                            color: colorScheme
                                .onSurfaceVariant,
                          );
                        },
                      )
                    : Icon(
                        Icons.inventory_2_outlined,

                        color:
                            colorScheme.onSurfaceVariant,
                      ),
              ),
            ),

            const SizedBox(width: 14),

            // Product name and stock status.

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Text(
                    product.title,

                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,

                    style: theme.textTheme.bodyMedium
                        ?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    isOutOfStock
                        ? l10n.outOfStock
                        : '${l10n.remainingStock}: '
                            '${numberFormat.format(product.stock)}',

                    style: theme.textTheme.bodySmall
                        ?.copyWith(
                      color: stockColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // Stock quantity badge.

            Container(
              constraints: const BoxConstraints(
                minWidth: 38,
              ),

              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),

              decoration: BoxDecoration(
                color: stockColor.withValues(
                  alpha: 0.12,
                ),

                borderRadius:
                    BorderRadius.circular(10),
              ),

              child: Text(
                numberFormat.format(product.stock),

                textAlign: TextAlign.center,

                style: theme.textTheme.titleSmall
                    ?.copyWith(
                  color: stockColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}