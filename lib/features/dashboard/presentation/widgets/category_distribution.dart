import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/products/presentation/widgets/product_filter.dart'
    show productCategoryLabel;

import '../cubit/dashboard_state.dart';

class CategoryDistribution extends StatefulWidget {
  final Map<String, int>? categories;
  final DashboardStatus status;
  final VoidCallback? onRetry;

  const CategoryDistribution({
    super.key,
    required this.categories,
    required this.status,
    this.onRetry,
  });

  @override
  State<CategoryDistribution> createState() =>
      _CategoryDistributionState();
}

class _CategoryDistributionState
    extends State<CategoryDistribution> {
  bool _showAll = false;

  static const int _visibleCount = 5;

  // Format unknown category names.

  String _formatCategory(String category) {
    return category
        .split('-')
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              word[0].toUpperCase() +
              word.substring(1),
        )
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toLanguageTag();

    final numberFormat =
        NumberFormat.decimalPattern(locale);

    final percentFormat =
        NumberFormat.percentPattern(locale)
          ..maximumFractionDigits = 1;

    final categories =
        widget.categories ?? const <String, int>{};

    final hasData = widget.categories != null;

    final sortedCategories = categories.entries
        .where((entry) => entry.value > 0)
        .toList()
      ..sort((a, b) {
        final result = b.value.compareTo(a.value);

        return result != 0
            ? result
            : a.key.compareTo(b.key);
      });

    final total = sortedCategories.fold<int>(
      0,
      (sum, entry) => sum + entry.value,
    );

    final visibleCategories = _showAll
        ? sortedCategories
        : sortedCategories
            .take(_visibleCount)
            .toList();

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
                  Icons.pie_chart_outline_rounded,
                  color: colorScheme.primary,
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    l10n.categoryDistribution,

                    style: theme.textTheme.titleMedium
                        ?.copyWith(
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

            // Initial error.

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
                      l10n.categoryLoadFailed,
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

            // Refresh indicator.

            if (isRefreshing) ...[
              LinearProgressIndicator(
                minHeight: 3,

                color: colorScheme.primary,

                borderRadius:
                    BorderRadius.circular(8),
              ),

              const SizedBox(height: 16),
            ],

            // Previously loaded data.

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
                                  FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      l10n.categoryLoadFailed,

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

              const SizedBox(height: 20),
            ],

            // Empty state.

            if (hasData &&
                sortedCategories.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),

                  child: Column(
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 40,

                        color:
                            colorScheme.onSurfaceVariant,
                      ),

                      const SizedBox(height: 12),

                      Text(
                        l10n.noData,

                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),

            // Categories list.

            for (final category
                in visibleCategories) ...[
              _CategoryItem(
                title: productCategoryLabel(
                  l10n,
                  category.key,

                  fallback: _formatCategory(
                    category.key,
                  ),
                ),

                count: numberFormat.format(
                  category.value,
                ),

                percentage: total == 0
                    ? 0.0
                    : category.value / total,

                percentageText: percentFormat.format(
                  total == 0
                      ? 0.0
                      : category.value / total,
                ),

                color: colorScheme.primary,
              ),

              const SizedBox(height: 18),
            ],

            // Show more or less.

            if (sortedCategories.length >
                _visibleCount)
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
        ),
      ),
    );
  }

  // Lightweight loading skeleton.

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
            for (int i = 0; i < 4; i++) ...[
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment:
                          AlignmentDirectional.centerStart,

                      child: FractionallySizedBox(
                        widthFactor: 0.6,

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
                    ),
                  ),

                  Container(
                    width: 48,
                    height: 14,

                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,

                      borderRadius:
                          BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                height: 8,

                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,

                  borderRadius:
                      BorderRadius.circular(8),
                ),
              ),

              const SizedBox(height: 20),
            ],

            LinearProgressIndicator(
              minHeight: 3,

              color: colors.primary,

              borderRadius:
                  BorderRadius.circular(8),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryItem extends StatelessWidget {
  final String title;
  final String count;
  final double percentage;
  final String percentageText;
  final Color color;

  const _CategoryItem({
    required this.title,
    required this.count,
    required this.percentage,
    required this.percentageText,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final progress =
        percentage.clamp(0.0, 1.0).toDouble();

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [
        SizedBox(
          width: double.infinity,

          child: Wrap(
            alignment: WrapAlignment.spaceBetween,

            crossAxisAlignment:
                WrapCrossAlignment.center,

            spacing: 12,
            runSpacing: 6,

            children: [
              Text(
                title,

                maxLines: 2,
                overflow: TextOverflow.ellipsis,

                style: theme.textTheme.bodyMedium
                    ?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),

              Text(
                '$count ($percentageText)',

                style: theme.textTheme.bodySmall
                    ?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        LinearProgressIndicator(
          value: progress,

          minHeight: 9,

          color: color,

          backgroundColor:
              colorScheme.surfaceContainerHighest,

          borderRadius:
              BorderRadius.circular(8),

          semanticsLabel: title,

          semanticsValue: percentageText,
        ),
      ],
    );
  }
}