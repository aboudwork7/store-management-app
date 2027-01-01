import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'package:store/l10n/app_localizations.dart';

import '../../data/models/invoice_model.dart';
import '../../data/repositories/invoices_repository.dart';

import '../cubit/invoices_cubit.dart';
import '../cubit/invoices_state.dart';

import '../widgets/invoice_card.dart';
import '../widgets/invoice_item_tile.dart';
import '../widgets/invoice_summary.dart';

import 'invoices_screen.dart' show invoiceFailureMessage;

class InvoiceDetailsScreen extends StatelessWidget {
  final InvoicesRepository repository;
  final int invoiceId;

  const InvoiceDetailsScreen({
    super.key,
    required this.repository,
    required this.invoiceId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => InvoicesCubit(repository)
        ..loadInvoiceDetails(invoiceId),
      child: const _InvoiceDetailsView(),
    );
  }
}

class _InvoiceDetailsView extends StatelessWidget {
  const _InvoiceDetailsView();

  Future<void> _changeStatus(
    BuildContext context,
    InvoiceModel invoice, {
    required bool approve,
  }) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<InvoicesCubit>();
    final invoiceId = invoice.id;

    if (invoiceId == null || cubit.state.isBusy) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            approve
                ? l10n.invoiceApprove
                : l10n.invoiceCancel,
          ),
          content: Text(
            approve
                ? l10n.invoiceConfirmApprove
                : l10n.invoiceConfirmCancel,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: Text(l10n.back),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: Text(l10n.confirm),
            ),
          ],
        );
      },
    );

    if (!context.mounted ||
        cubit.isClosed ||
        confirmed != true) {
      return;
    }

    if (approve) {
      await cubit.approveInvoice(invoiceId);
    } else {
      await cubit.cancelInvoice(invoiceId);
    }
  }

  void _showMessage(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final colors = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: TextStyle(
              color: isError
                  ? colors.onError
                  : colors.onInverseSurface,
            ),
          ),
          backgroundColor: isError
              ? colors.error
              : colors.inverseSurface,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<InvoicesCubit, InvoicesState>(
      listenWhen: (previous, current) =>
          previous.actionStatus != current.actionStatus,

      listener: (context, state) {
        if (state.actionStatus ==
            InvoiceActionStatus.success) {
          final message =
              state.action == InvoiceAction.approve
                  ? l10n.invoiceApproveSuccess
                  : l10n.invoiceCancelSuccess;

          _showMessage(context, message);

          context.read<InvoicesCubit>().clearAction();
        }

        if (state.actionStatus ==
            InvoiceActionStatus.failure) {
          _showMessage(
            context,
            invoiceFailureMessage(
              l10n,
              state.actionFailure,
            ),
            isError: true,
          );

          context.read<InvoicesCubit>().clearAction();
        }
      },

      builder: (context, state) {
        final invoice = state.selectedInvoice;

        return PopScope<dynamic>(
          canPop: !state.isBusy,

          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.invoiceDetails),
              actions: [
                IconButton(
                  tooltip: l10n.refresh,
                  onPressed: state.isBusy
                      ? null
                      : () {
                          context
                              .read<InvoicesCubit>()
                              .refreshDetails();
                        },
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),

            body: _buildBody(context, state),

            bottomNavigationBar:
                invoice == null || invoice.isCancelled
                    ? null
                    : _buildActions(
                        context,
                        invoice,
                        state,
                      ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    InvoicesState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final invoice = state.selectedInvoice;

    if (state.isLoadingDetails && invoice == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state.detailsStatus ==
        InvoicesStatus.failure) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: 48,
                color: Theme.of(context)
                    .colorScheme
                    .error,
              ),
              const SizedBox(height: 16),
              Text(
                invoiceFailureMessage(
                  l10n,
                  state.detailsFailure,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: state.isBusy
                    ? null
                    : () {
                        context
                            .read<InvoicesCubit>()
                            .refreshDetails();
                      },
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    if (invoice == null) {
      return Center(
        child: Text(l10n.noData),
      );
    }

    return Column(
      children: [
        if (state.isBusy || state.isLoadingDetails)
          const LinearProgressIndicator(),

        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              if (!state.isBusy) {
                await context
                    .read<InvoicesCubit>()
                    .refreshDetails();
              }
            },

            child: ListView(
              physics:
                  const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _InvoiceHeader(invoice: invoice),

                const SizedBox(height: 16),

                _CustomerInformation(invoice: invoice),

                const SizedBox(height: 24),

                Text(
                  l10n.products,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge,
                ),

                const SizedBox(height: 12),

                ...invoice.items.map(
                  (item) => InvoiceItemTile(
                    item: item,
                    currencyCode: invoice.currencyCode,
                  ),
                ),

                const SizedBox(height: 24),

                InvoiceSummary(
                  invoice: invoice,
                ),

                if (invoice.isCancelled) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context)
                        .colorScheme
                        .errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.invoiceCancelledNotice,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActions(
    BuildContext context,
    InvoiceModel invoice,
    InvoicesState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (invoice.isDraft) ...[
              FilledButton.icon(
                onPressed: state.isBusy
                    ? null
                    : () => _changeStatus(
                          context,
                          invoice,
                          approve: true,
                        ),
                icon: const Icon(
                  Icons.check_circle_outline,
                ),
                label: Text(l10n.invoiceApprove),
              ),

              const SizedBox(height: 8),
            ],

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.error,
              ),
              onPressed: state.isBusy
                  ? null
                  : () => _changeStatus(
                        context,
                        invoice,
                        approve: false,
                      ),
              icon: const Icon(Icons.cancel_outlined),
              label: Text(l10n.invoiceCancel),
            ),
          ],
        ),
      ),
    );
  }
}

class _InvoiceHeader extends StatelessWidget {
  final InvoiceModel invoice;

  const _InvoiceHeader({
    required this.invoice,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final locale =
        Localizations.localeOf(context).toLanguageTag();

    final formattedDate = DateFormat.yMMMd(locale)
        .add_jm()
        .format(invoice.createdAt.toLocal());

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 32,
                  color: theme.colorScheme.primary,
                ),

                const Spacer(),

                InvoiceStatusBadge(
                  status: invoice.status,
                ),
              ],
            ),

            const SizedBox(height: 16),

            Text(
              l10n.invoiceNumber,
              style: theme.textTheme.bodyMedium,
            ),

            const SizedBox(height: 4),

            Text(
              invoice.invoiceNumber,
              textDirection: TextDirection.ltr,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const Divider(height: 32),

            _InformationRow(
              label: l10n.invoiceDate,
              value: formattedDate,
              icon: Icons.calendar_today_outlined,
            ),

            const SizedBox(height: 12),

            _InformationRow(
              label: l10n.invoiceSourceCart,
              value: '#${invoice.sourceCartId}',
              icon: Icons.shopping_cart_outlined,
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerInformation extends StatelessWidget {
  final InvoiceModel invoice;

  const _CustomerInformation({
    required this.invoice,
  });

  String _readText(Object? value) {
    return value is String ? value.trim() : '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final snapshot = invoice.customerSnapshot;

    final email = _readText(snapshot['email']);
    final phone = _readText(snapshot['phone']);

    final addressData = snapshot['address'];

    final address = addressData is Map<String, dynamic>
        ? [
            _readText(addressData['street']),
            _readText(addressData['city']),
            _readText(addressData['state']),
            _readText(addressData['postal_code']),
            _readText(addressData['country']),
          ].where((value) => value.isNotEmpty).join(', ')
        : '';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.cartCustomer,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium,
            ),

            const Divider(height: 24),

            _InformationRow(
              label: l10n.cartCustomer,
              value: invoice.customerName,
              icon: Icons.person_outline,
            ),

            if (email.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InformationRow(
                label: l10n.userEmail,
                value: email,
                icon: Icons.email_outlined,
                textDirection: TextDirection.ltr,
              ),
            ],

            if (phone.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InformationRow(
                label: l10n.userPhone,
                value: phone,
                icon: Icons.phone_outlined,
                textDirection: TextDirection.ltr,
              ),
            ],

            if (address.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InformationRow(
                label: l10n.userAddress,
                value: address,
                icon: Icons.location_on_outlined,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InformationRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final TextDirection? textDirection;

  const _InformationRow({
    required this.label,
    required this.value,
    required this.icon,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 22,
          color: theme.colorScheme.primary,
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall,
              ),

              const SizedBox(height: 4),

              Text(
                value,
                textDirection: textDirection,
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}