import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import '../cubit/dashboard_state.dart';

class SummaryCard extends StatelessWidget {
  final String title;
  final int? value;
  final IconData icon;
  final Color color;
  final DashboardStatus status;
  final VoidCallback? onTap;
  final VoidCallback? onRetry;

  const SummaryCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.status,
    this.onTap,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toString();

    final currentValue = value;

    final isLoading =
        status == DashboardStatus.loading ||
        status == DashboardStatus.initial;

    final isInitialLoading =
        isLoading && currentValue == null;

    final isRefreshing =
        isLoading && currentValue != null;

    final hasError =
        status == DashboardStatus.failure;

    final hasStaleData =
        hasError && currentValue != null;

    final accentColor =
        theme.brightness == Brightness.dark
            ? Color.lerp(
                color,
                Colors.white,
                0.3,
              )!
            : color;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,

      color: colorScheme.surfaceContainerLow,

      clipBehavior: Clip.antiAlias,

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

      child: InkWell(
        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.all(18),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            mainAxisSize: MainAxisSize.min,

            children: [
              // Header.

              Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,

                children: [
                  Container(
                    width: 44,
                    height: 44,

                    decoration: BoxDecoration(
                      color: accentColor.withValues(
                        alpha: 0.12,
                      ),

                      borderRadius:
                          BorderRadius.circular(14),
                    ),

                    child: Icon(
                      icon,
                      color: accentColor,
                      size: 24,
                    ),
                  ),

                  if (hasError)
                    Icon(
                      Icons.warning_amber_rounded,
                      color: colorScheme.error,
                      size: 20,
                      semanticLabel: l10n.error,
                    )
                  else if (onTap != null)
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 15,
                      color: colorScheme.onSurfaceVariant,
                    ),
                ],
              ),

              const SizedBox(height: 18),

              // Initial loading skeleton.

              if (isInitialLoading)
                Semantics(
                  label: l10n.loading,

                  child: ExcludeSemantics(
                    child: FractionallySizedBox(
                      alignment:
                          AlignmentDirectional.centerStart,

                      widthFactor: 0.65,

                      child: Container(
                        height: 30,

                        decoration: BoxDecoration(
                          color: colorScheme
                              .surfaceContainerHighest,

                          borderRadius:
                              BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                )

              // Available statistics.

              else
                Text(
                  currentValue == null
                      ? '—'
                      : NumberFormat.decimalPattern(
                          locale,
                        ).format(currentValue),

                  semanticsLabel: currentValue == null
    ? l10n.noData
    : null,

                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,

                  style: theme.textTheme.headlineMedium
                      ?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),

              const SizedBox(height: 6),

              // Statistics title.

              Text(
                title,

                maxLines: 2,
                overflow: TextOverflow.ellipsis,

                style: theme.textTheme.bodyMedium
                    ?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),

              // Initial loading indicator.

              if (isInitialLoading) ...[
                const SizedBox(height: 12),

                LinearProgressIndicator(
                  minHeight: 3,
                  color: accentColor,

                  backgroundColor:
                      accentColor.withValues(
                    alpha: 0.12,
                  ),

                  borderRadius:
                      BorderRadius.circular(8),
                ),
              ],

              // Refresh existing data.

              if (isRefreshing) ...[
                const SizedBox(height: 12),

                LinearProgressIndicator(
                  minHeight: 3,
                  color: accentColor,

                  backgroundColor:
                      accentColor.withValues(
                    alpha: 0.12,
                  ),

                  borderRadius:
                      BorderRadius.circular(8),
                ),
              ],

              // Previous data indicator.

              if (hasStaleData) ...[
                const SizedBox(height: 10),

                Container(
                  padding:
                      const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),

                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,

                    borderRadius:
                        BorderRadius.circular(8),
                  ),

                  child: Text(
                    l10n.dashboardStaleData,

                    style: theme.textTheme.labelSmall
                        ?.copyWith(
                      color:
                          colorScheme.onErrorContainer,

                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],

              // Retry button.

              if (hasError && onRetry != null) ...[
                const SizedBox(height: 4),

                TextButton(
                  onPressed: onRetry,

                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.error,

                    padding: EdgeInsets.zero,
                  ),

                  child: Text(
                    l10n.retry,

                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}