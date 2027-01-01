import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/carts/domain/cart_validator.dart';

import '../../data/dao/invoice_dao.dart';
import '../../data/models/invoice_model.dart';
import '../../data/repositories/invoices_repository.dart';

import '../../domain/invoice_generator.dart';

import '../cubit/invoices_cubit.dart';
import '../cubit/invoices_state.dart';

import '../widgets/invoice_card.dart';

// Shared invoice error messages

String invoiceFailureMessage(
  AppLocalizations l10n,
  InvoiceFailure? failure,
) {
  if (failure == null) {
    return l10n.unknownError;
  }

  final issues = failure.validationIssues;

  if (issues.contains(
    CartValidationIssue.insufficientStock,
  )) {
    return l10n.cartInsufficientStock;
  }

  if (issues.contains(
    CartValidationIssue.customerRequired,
  )) {
    return l10n.cartCustomerRequired;
  }

  if (issues.contains(
    CartValidationIssue.itemsRequired,
  )) {
    return l10n.cartItemsRequired;
  }

  if (issues.contains(
    CartValidationIssue.invalidDiscount,
  )) {
    return l10n.cartInvalidDiscount;
  }

  if (issues.contains(
    CartValidationIssue.draftMustBeSaved,
  )) {
    return l10n.invoiceCartMustBeSaved;
  }

  if (issues.contains(
    CartValidationIssue.alreadyInvoiced,
  )) {
    return l10n.cartAlreadyInvoiced;
  }

  // Database errors

  final daoError = failure.daoError;

  if (daoError != null) {
    return switch (daoError) {
      InvoiceDaoError.invalidAccount =>
        l10n.unauthorizedError,

      InvoiceDaoError.cartChanged =>
        l10n.invoiceCartChanged,

      InvoiceDaoError.alreadyInvoiced =>
        l10n.cartAlreadyInvoiced,

      InvoiceDaoError.invoiceNotFound ||
      InvoiceDaoError.cartNotFound =>
        l10n.notFoundError,

      InvoiceDaoError.invalidStatusTransition =>
        l10n.invoiceInvalidStatus,

      _ => l10n.validationError,
    };
  }

  // Invoice generation errors

  final generationError =
      failure.generationError;

  if (generationError != null) {
    return switch (generationError) {
      InvoiceGenerationError.stockNotVerified =>
        l10n.cartStockUnknown,

      InvoiceGenerationError.calculationFailed =>
        l10n.cartTotalsUnavailable,

      _ => l10n.validationError,
    };
  }

  // API errors

  return switch (failure.apiErrorType) {
    ApiErrorType.connection =>
      l10n.connectionError,

    ApiErrorType.timeout =>
      l10n.timeoutError,

    ApiErrorType.unauthorized =>
      l10n.unauthorizedError,

    ApiErrorType.forbidden =>
      l10n.forbiddenError,

    ApiErrorType.notFound =>
      l10n.notFoundError,

    ApiErrorType.validation =>
      l10n.validationError,

    ApiErrorType.rateLimited =>
      l10n.rateLimitedError,

    ApiErrorType.server =>
      l10n.serverError,

    ApiErrorType.badCertificate =>
      l10n.badCertificateError,

    ApiErrorType.cancelled =>
      l10n.cancelledError,

    _ => l10n.unknownError,
  };
}

// Main screen

class InvoicesScreen extends StatelessWidget {
  final InvoicesRepository repository;

  const InvoicesScreen({
    super.key,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => InvoicesCubit(repository)
        ..initialize(),

      child: const _InvoicesView(),
    );
  }
}

class _InvoicesView extends StatefulWidget {
  const _InvoicesView();

  @override
  State<_InvoicesView> createState() =>
      _InvoicesViewState();
}

class _InvoicesViewState
    extends State<_InvoicesView> {
  final _searchController =
      TextEditingController();

  // Navigation

  Future<void> _openRoute(
    String route, {
    Object? arguments,
  }) async {
    final cubit = context.read<InvoicesCubit>();

    await Navigator.pushNamed<dynamic>(
      context,
      route,

      arguments: arguments,
    );

    if (!mounted || cubit.isClosed) return;

    await cubit.refreshInvoices();
  }

  // Select date range

  Future<void> _selectDateRange() async {
    final l10n = AppLocalizations.of(context);

    final cubit = context.read<InvoicesCubit>();

    final state = cubit.state;

    final firstDate = DateTime(2000);

    final lastDate = DateTime(2100, 12, 31);

    DateTimeRange? initialRange;

    if (state.fromInclusive != null &&
        state.toExclusive != null) {
      final start = DateUtils.dateOnly(
        state.fromInclusive!.toLocal(),
      );

      final exclusiveEnd =
          state.toExclusive!.toLocal();

      final end = DateTime(
        exclusiveEnd.year,
        exclusiveEnd.month,
        exclusiveEnd.day - 1,
      );

      if (!start.isBefore(firstDate) &&
          !end.isAfter(lastDate) &&
          !end.isBefore(start)) {
        initialRange = DateTimeRange(
          start: start,

          end: end,
        );
      }
    }

    final result = await showDateRangePicker(
      context: context,

      firstDate: firstDate,

      lastDate: lastDate,

      initialDateRange: initialRange,

      helpText: l10n.invoiceDateFilter,

      saveText: l10n.confirm,
    );

    if (!mounted ||
        cubit.isClosed ||
        result == null) {
      return;
    }

    final start = DateTime(
      result.start.year,
      result.start.month,
      result.start.day,
    );

    final exclusiveEnd = DateTime(
      result.end.year,
      result.end.month,
      result.end.day + 1,
    );

    await cubit.setDateRange(
      fromInclusive: start,

      toExclusive: exclusiveEnd,
    );
  }

  // Date filter label

  String _dateFilterLabel(
    AppLocalizations l10n,
    InvoicesState state,
  ) {
    final from = state.fromInclusive;

    final to = state.toExclusive;

    if (from == null || to == null) {
      return l10n.invoiceDateFilter;
    }

    final formatter = DateFormat.yMMMd(
      l10n.localeName,
    );

    final localEnd = to.toLocal();

    final inclusiveEnd = DateTime(
      localEnd.year,
      localEnd.month,
      localEnd.day - 1,
    );

    return '${formatter.format(from.toLocal())}'
        ' – '
        '${formatter.format(inclusiveEnd)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final cubit = context.read<InvoicesCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.invoices),

        actions: [
          IconButton(
            tooltip: l10n.refresh,

            onPressed: cubit.refreshInvoices,

            icon: const Icon(
              Icons.refresh,
            ),
          ),
        ],
      ),

      body: BlocBuilder<
          InvoicesCubit,
          InvoicesState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: cubit.refreshInvoices,

            child: ListView.builder(
              physics:
                  const AlwaysScrollableScrollPhysics(),

              padding: const EdgeInsets.all(16),

              itemCount: state.invoices.length + 2,

              itemBuilder: (context, index) {
                // Filters

                if (index == 0) {
                  return _buildFilters(
                    context,
                    state,
                  );
                }

                // Footer

                if (index ==
                    state.invoices.length + 1) {
                  return _buildFooter(
                    context,
                    state,
                  );
                }

                // Invoice card

                final invoice =
                    state.invoices[index - 1];

                return InvoiceCard(
                  key: ValueKey(invoice.id),

                  invoice: invoice,

                  onTap: () {
                    final invoiceId = invoice.id;

                    if (invoiceId != null) {
                      _openRoute(
                        AppRoutes.invoiceDetails,

                        arguments: invoiceId,
                      );
                    }
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }

  // Search and filters

  Widget _buildFilters(
    BuildContext context,
    InvoicesState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final cubit = context.read<InvoicesCubit>();

    final numbers = NumberFormat.decimalPattern(
      l10n.localeName,
    );

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [
        // Search

        TextField(
          controller: _searchController,

          onChanged: cubit.setQuery,

          decoration: InputDecoration(
            hintText: l10n.invoiceSearchHint,

            prefixIcon: const Icon(
              Icons.search,
            ),

            suffixIcon: state.query.isNotEmpty
                ? IconButton(
                    tooltip: l10n.clearSearch,

                    icon: const Icon(Icons.close),

                    onPressed: () {
                      _searchController.clear();

                      cubit.setQuery('');
                    },
                  )
                : null,

            border: OutlineInputBorder(
              borderRadius:
                  BorderRadius.circular(14),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Status filters

        Wrap(
          spacing: 8,

          runSpacing: 8,

          children: [
            ChoiceChip(
              label: Text(
                l10n.invoiceAllStatuses,
              ),

              selected:
                  state.statusFilter == null,

              onSelected: (selected) {
                if (selected) {
                  cubit.setStatusFilter(null);
                }
              },
            ),

            for (final status in InvoiceStatus.values)
              ChoiceChip(
                label: Text(
                  invoiceStatusLabel(
                    l10n,
                    status,
                  ),
                ),

                selected:
                    state.statusFilter == status,

                onSelected: (selected) {
                  if (selected) {
                    cubit.setStatusFilter(status);
                  }
                },
              ),
          ],
        ),

        const SizedBox(height: 12),

        // Date filter

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _selectDateRange,

                icon: const Icon(
                  Icons.date_range_outlined,
                ),

                label: Text(
                  _dateFilterLabel(
                    l10n,
                    state,
                  ),

                  maxLines: 2,
                ),

                style: OutlinedButton.styleFrom(
                  minimumSize:
                      const Size(0, 48),
                ),
              ),
            ),

            if (state.fromInclusive != null ||
                state.toExclusive != null)
              IconButton(
                tooltip: l10n.cancel,

                icon: const Icon(
                  Icons.close,
                ),

                onPressed: () {
                  cubit.setDateRange();
                },
              ),
          ],
        ),

        // Clear all filters

        if (state.hasFilters)
          Align(
            alignment:
                AlignmentDirectional.centerStart,

            child: TextButton.icon(
              onPressed: () {
                _searchController.clear();

                cubit.clearFilters();
              },

              icon: const Icon(
                Icons.filter_alt_off_outlined,
              ),

              label: Text(
                l10n.invoiceClearFilters,
              ),
            ),
          ),

        const SizedBox(height: 12),

        if (state.listStatus ==
            InvoicesStatus.success)
          Text(
            '${l10n.invoices}: '
            '${numbers.format(state.invoices.length)}',

            style: theme.textTheme.titleMedium
                ?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),

        if (state.isRefreshing)
          const LinearProgressIndicator(),

        const SizedBox(height: 16),
      ],
    );
  }

  // List status

  Widget _buildFooter(
    BuildContext context,
    InvoicesState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final cubit = context.read<InvoicesCubit>();

    // Loading

    if (state.listStatus ==
            InvoicesStatus.initial ||
        state.isLoading) {
      if (state.invoices.isNotEmpty) {
        return const SizedBox.shrink();
      }

      return const Padding(
        padding: EdgeInsets.all(32),

        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    // Error

    if (state.listStatus ==
        InvoicesStatus.failure) {
      return Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          children: [
            Icon(
              Icons.error_outline,

              color: colors.error,

              size: 48,
            ),

            const SizedBox(height: 12),

            Text(
              invoiceFailureMessage(
                l10n,
                state.listFailure,
              ),

              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 12),

            FilledButton.icon(
              onPressed: cubit.refreshInvoices,

              icon: const Icon(Icons.refresh),

              label: Text(l10n.retry),
            ),
          ],
        ),
      );
    }

    // Empty invoice list

    if (state.invoices.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),

        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,

              color: colors.onSurfaceVariant,

              size: 64,
            ),

            const SizedBox(height: 16),

            Text(
              state.hasFilters
                  ? l10n.invoiceNoMatches
                  : l10n.invoiceNoInvoices,

              textAlign: TextAlign.center,
            ),

            if (!state.hasFilters) ...[
              const SizedBox(height: 16),

              OutlinedButton.icon(
                onPressed: () {
                  _openRoute(AppRoutes.carts);
                },

                icon: const Icon(
                  Icons.shopping_cart_outlined,
                ),

                label: Text(l10n.carts),
              ),
            ],
          ],
        ),
      );
    }

    return const SizedBox(height: 16);
  }

  @override
  void dispose() {
    _searchController.dispose();

    super.dispose();
  }
}