import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';

import '../cubit/dashboard_state.dart';

class TasksSummary extends StatelessWidget {
  final int? completedTasks;
  final int? pendingTasks;

  final DashboardStatus status;

  final VoidCallback? onRetry;

  const TasksSummary({
    super.key,
    required this.completedTasks,
    required this.pendingTasks,
    required this.status,
    this.onRetry,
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

    final percentFormat =
        NumberFormat.percentPattern(locale)
          ..maximumFractionDigits = 1;

    final hasData =
        completedTasks != null &&
        pendingTasks != null;

    final completed = completedTasks ?? 0;
    final pending = pendingTasks ?? 0;

    final total = completed + pending;

    final completionRate = total == 0
        ? 0.0
        : (completed / total)
            .clamp(0.0, 1.0)
            .toDouble();

    final isLoading =
        status == DashboardStatus.loading ||
        status == DashboardStatus.initial;

    final hasError =
        status == DashboardStatus.failure;

    final isInitialLoading =
        isLoading && !hasData;

    final isRefreshing =
        isLoading && hasData;

    final hasStaleData =
        hasError && hasData;

    final completedColor =
        theme.brightness == Brightness.dark
            ? Colors.green.shade300
            : Colors.green.shade700;

    final pendingColor =
        theme.brightness == Brightness.dark
            ? Colors.orange.shade300
            : Colors.orange.shade900;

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
                  Icons.task_alt_rounded,
                  color: colorScheme.primary,
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    l10n.tasksSummary,

                    style: theme.textTheme.titleMedium
                        ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Initial loading skeleton.

            if (isInitialLoading)
              _buildSkeleton(context),

            // Error without previous data.

            if (hasError && !hasData)
              _buildError(
                context,
                hasStaleData: false,
              ),

            // Refresh existing data.

            if (isRefreshing) ...[
              LinearProgressIndicator(
                minHeight: 3,

                color: colorScheme.primary,

                borderRadius:
                    BorderRadius.circular(8),
              ),

              const SizedBox(height: 20),
            ],

            // Previously loaded data warning.

            if (hasStaleData) ...[
              _buildError(
                context,
                hasStaleData: true,
              ),

              const SizedBox(height: 20),
            ],

            // Empty state.

            if (hasData && total == 0) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),

                  child: Column(
                    children: [
                      Icon(
                        Icons.assignment_outlined,

                        color:
                            colorScheme.onSurfaceVariant,

                        size: 42,
                      ),

                      const SizedBox(height: 12),

                      Text(
                        l10n.noTasks,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),
            ],

            // Completion ring.

            if (hasData && total > 0) ...[
              _buildCompletionRing(
                context,

                completionRate: completionRate,

                percentageText: percentFormat.format(
                  completionRate,
                ),

                completedColor: completedColor,

                pendingColor: pendingColor,
              ),

              const SizedBox(height: 28),
            ],

            // Statistics are shown only when data exists.

            if (hasData) ...[
              _TaskSummaryItem(
                title: l10n.completedTasks,

                value: numberFormat.format(completed),

                color: completedColor,

                icon: Icons.check_circle_outline_rounded,
              ),

              const SizedBox(height: 16),

              _TaskSummaryItem(
                title: l10n.pendingTasks,

                value: numberFormat.format(pending),

                color: pendingColor,

                icon: Icons.schedule_rounded,
              ),

              const Divider(height: 32),

              _TaskSummaryItem(
                title: l10n.totalTasks,

                value: numberFormat.format(total),

                color: colorScheme.primary,

                icon: Icons.assignment_outlined,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Animated completion ring.

  Widget _buildCompletionRing(
    BuildContext context, {
    required double completionRate,
    required String percentageText,
    required Color completedColor,
    required Color pendingColor,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final disableAnimations =
        MediaQuery.of(context).disableAnimations;

    return Center(
      child: Semantics(
        label: l10n.completionRate,
        value: percentageText,

        child: ExcludeSemantics(
          child: SizedBox(
            width: 156,
            height: 156,

            child: Stack(
              alignment: Alignment.center,

              children: [
                SizedBox.expand(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: disableAnimations
                          ? completionRate
                          : 0.0,

                      end: completionRate,
                    ),

                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(
                            milliseconds: 650,
                          ),

                    curve: Curves.easeOutCubic,

                    builder: (context, value, child) {
                      return CircularProgressIndicator(
                        value: value.clamp(
                          0.0,
                          1.0,
                        ).toDouble(),

                        strokeWidth: 12,

                        strokeCap: StrokeCap.round,

                        color: completedColor,

                        backgroundColor:
                            pendingColor.withValues(
                          alpha: 0.20,
                        ),
                      );
                    },
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(18),

                  child: FittedBox(
                    fit: BoxFit.scaleDown,

                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        Text(
                          percentageText,

                          style: theme.textTheme
                              .headlineMedium
                              ?.copyWith(
                            color: completedColor,

                            fontWeight:
                                FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          l10n.completionRate,

                          style: theme.textTheme
                              .bodySmall
                              ?.copyWith(
                            color: colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Error and stale data states.

  Widget _buildError(
    BuildContext context, {
    required bool hasStaleData,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    if (!hasStaleData) {
      return Center(
        child: Column(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: colorScheme.error,
              size: 36,
            ),

            const SizedBox(height: 12),

            Text(
              l10n.tasksLoadFailed,
              textAlign: TextAlign.center,
            ),

            if (onRetry != null)
              TextButton.icon(
                onPressed: onRetry,

                icon: const Icon(
                  Icons.refresh_rounded,
                ),

                label: Text(l10n.retry),
              ),
          ],
        ),
      );
    }

    return Container(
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

                color: colorScheme.onErrorContainer,
                size: 20,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  l10n.dashboardStaleData,

                  style: theme.textTheme.bodyMedium
                      ?.copyWith(
                    fontWeight: FontWeight.bold,

                    color:
                        colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            l10n.tasksLoadFailed,

            style: theme.textTheme.bodySmall
                ?.copyWith(
              color: colorScheme.onErrorContainer,
            ),
          ),

          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,

              icon: const Icon(
                Icons.refresh_rounded,
              ),

              label: Text(l10n.retry),
            ),
        ],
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
            Center(
              child: Container(
                width: 140,
                height: 140,

                decoration: BoxDecoration(
                  shape: BoxShape.circle,

                  border: Border.all(
                    color: colors.surfaceContainerHighest,
                    width: 12,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            for (int i = 0; i < 3; i++) ...[
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,

                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,

                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Align(
                      alignment:
                          AlignmentDirectional.centerStart,

                      child: FractionallySizedBox(
                        widthFactor: 0.65,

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
                    width: 36,
                    height: 16,

                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,

                      borderRadius:
                          BorderRadius.circular(6),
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

class _TaskSummaryItem extends StatelessWidget {
  final String title;
  final String value;

  final Color color;
  final IconData icon;

  const _TaskSummaryItem({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Container(
          width: 38,
          height: 38,

          decoration: BoxDecoration(
            color: color.withValues(
              alpha: 0.12,
            ),

            borderRadius:
                BorderRadius.circular(12),
          ),

          child: Icon(
            icon,
            color: color,
            size: 22,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Text(
            title,

            style: theme.textTheme.bodyMedium
                ?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        const SizedBox(width: 8),

        Text(
          value,

          style: theme.textTheme.titleMedium
              ?.copyWith(
            color: color,

            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}