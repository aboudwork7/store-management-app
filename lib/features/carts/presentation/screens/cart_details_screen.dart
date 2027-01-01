import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/invoices/data/repositories/invoices_repository.dart';
import 'package:store/features/invoices/presentation/cubit/invoices_cubit.dart';
import 'package:store/features/invoices/presentation/cubit/invoices_state.dart';
import 'package:store/features/invoices/presentation/screens/invoices_screen.dart'
    show invoiceFailureMessage;

import '../../data/models/cart_model.dart';
import '../../data/models/cart_draft_model.dart';
import '../../data/repositories/carts_repository.dart';

import '../../domain/cart_calculator.dart';
import '../../domain/cart_totals.dart';

import '../widgets/cart_item_tile.dart';
import '../widgets/cart_summary.dart';

// Cart details status

enum _CartDetailsStatus {
  initial,
  loading,
  success,
  failure,
}

// Cart details state

class _CartDetailsState {
  final _CartDetailsStatus status;
  final CartModel? remoteCart;
  final CartDraftModel? draft;
  final String? customerName;
  final ApiErrorType? errorType;

  final int? invoiceId;
  final ApiErrorType? invoiceLookupError;

  const _CartDetailsState({
    this.status = _CartDetailsStatus.initial,
    this.remoteCart,
    this.draft,
    this.customerName,
    this.errorType,
    this.invoiceId,
    this.invoiceLookupError,
  });
}

// Cart details Cubit

class _CartDetailsCubit extends Cubit<_CartDetailsState> {
  final CartsRepository _repository;
  final InvoicesRepository _invoicesRepository;
  final String recordKey;

  CancelToken? _cancelToken;

  _CartDetailsCubit(
    this._repository,
    this._invoicesRepository,
    this.recordKey,
  ) : super(const _CartDetailsState());

  bool _isActive(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_cancelToken, token);
  }

  Future<void> load() async {
    if (isClosed) return;

    _cancelToken?.cancel();

    final token = CancelToken();
    _cancelToken = token;

    emit(
      const _CartDetailsState(
        status: _CartDetailsStatus.loading,
      ),
    );

    try {
      final match = RegExp(
        r'^(remote|local):([1-9]\d*)$',
      ).firstMatch(recordKey);

      final id = int.tryParse(
        match?.group(2) ?? '',
      );

      if (match == null || id == null) {
        emit(
          const _CartDetailsState(
            status: _CartDetailsStatus.failure,
            errorType: ApiErrorType.validation,
          ),
        );
        return;
      }

      final source = match.group(1);

      // Local cart

      if (source == 'local') {
        final draft = await _repository.getDraftById(id);

        if (!_isActive(token)) return;

        int? invoiceId;
        ApiErrorType? invoiceLookupError;

        // Find the invoice associated with an invoiced cart.

        if (draft.isInvoiced) {
          try {
            final invoice = await _invoicesRepository
                .getInvoiceByCartId(id);

            invoiceId = invoice?.id;

            if (invoiceId == null) {
              invoiceLookupError = ApiErrorType.notFound;
            }
          } catch (error) {
            invoiceLookupError = _mapError(error);
          }
        }

        if (!_isActive(token)) return;

        emit(
          _CartDetailsState(
            status: _CartDetailsStatus.success,
            draft: draft,
            customerName: draft.customerName,
            invoiceId: invoiceId,
            invoiceLookupError: invoiceLookupError,
          ),
        );

        return;
      }

      // Remote cart

      final cart = await _repository.fetchRemoteCartById(
        id,
        cancelToken: token,
      );

      if (!_isActive(token)) return;

      emit(
        _CartDetailsState(
          status: _CartDetailsStatus.success,
          remoteCart: cart,
        ),
      );

      // Load customer information.

      try {
        final customer = await _repository.getCustomerByKey(
          cart.customerKey,
          cancelToken: token,
        );

        if (!_isActive(token)) return;

        emit(
          _CartDetailsState(
            status: _CartDetailsStatus.success,
            remoteCart: cart,
            customerName: customer.fullName,
          ),
        );
      } catch (_) {
        // Keep the cart visible using the customer ID.
      }
    } catch (error) {
      if (!_isActive(token)) return;

      emit(
        _CartDetailsState(
          status: _CartDetailsStatus.failure,
          errorType: _mapError(error),
        ),
      );
    }
  }

  ApiErrorType _mapError(Object error) {
    if (error is ApiException) {
      return error.type;
    }

    if (error is DioException) {
      return ApiException.fromDioException(error).type;
    }

    return ApiErrorType.unknown;
  }

  @override
  Future<void> close() {
    _cancelToken?.cancel();
    return super.close();
  }
}

// Cart details screen

class CartDetailsScreen extends StatelessWidget {
  final CartsRepository repository;
  final InvoicesRepository invoicesRepository;
  final String recordKey;

  const CartDetailsScreen({
    super.key,
    required this.repository,
    required this.invoicesRepository,
    required this.recordKey,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<_CartDetailsCubit>(
          create: (_) => _CartDetailsCubit(
            repository,
            invoicesRepository,
            recordKey,
          )..load(),
        ),

        BlocProvider<InvoicesCubit>(
          create: (_) => InvoicesCubit(
            invoicesRepository,
          ),
        ),
      ],
      child: const _CartDetailsView(),
    );
  }
}

class _CartDetailsView extends StatelessWidget {
  const _CartDetailsView();

  // Open cart editor.

  Future<void> _openEditor(
    BuildContext context,
    _CartDetailsState state,
  ) async {
    if (context.read<InvoicesCubit>().state.isBusy) {
      return;
    }

    final Object? arguments =
        state.remoteCart ?? state.draft?.id;

    if (arguments == null ||
        state.draft?.isInvoiced == true) {
      return;
    }

    final result = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.cartEditor,
      arguments: arguments,
    );

    if (!context.mounted) return;

    if (result == true) {
      Navigator.pop<dynamic>(context, true);
    }
  }

  // Create invoice from local cart.

  Future<void> _createInvoice(
    BuildContext context,
    CartDraftModel draft,
  ) async {
    final l10n = AppLocalizations.of(context);

    final invoicesCubit = context.read<InvoicesCubit>();
    final detailsCubit = context.read<_CartDetailsCubit>();

    final cartId = draft.id;

    if (cartId == null ||
        draft.isInvoiced ||
        invoicesCubit.state.isBusy) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.cartCreateInvoice),

          content: Text(
            l10n.cartConfirmCreateInvoice,
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: Text(l10n.cancel),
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
        invoicesCubit.isClosed ||
        detailsCubit.isClosed ||
        confirmed != true ||
        invoicesCubit.state.isBusy) {
      return;
    }

    final currentDraft = detailsCubit.state.draft;

    if (currentDraft == null ||
        currentDraft.id != cartId ||
        currentDraft.isInvoiced) {
      return;
    }

    final invoice = await invoicesCubit.createInvoiceFromCart(
      cartId,
    );

    if (!context.mounted ||
        invoicesCubit.isClosed ||
        detailsCubit.isClosed) {
      return;
    }

    // Invoice creation failed.

    if (invoice == null) {
      final message = invoiceFailureMessage(
        l10n,
        invoicesCubit.state.actionFailure,
      );

      invoicesCubit.clearAction();

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
          ),
        );

      // Reload the cart in case its status changed.
      await detailsCubit.load();

      return;
    }

    final invoiceId = invoice.id;

    invoicesCubit.clearAction();

    if (invoiceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.unknownError),
        ),
      );

      await detailsCubit.load();
      return;
    }

    // Open the generated invoice.

    await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.invoiceDetails,
      arguments: invoiceId,
    );

    if (!context.mounted) return;

    // Refresh the carts list when returning.

    Navigator.pop<dynamic>(context, true);
  }

  // Refresh cart details.

  Future<void> _refreshCart(BuildContext context) async {
    if (context.read<InvoicesCubit>().state.isBusy) {
      return;
    }

    await context.read<_CartDetailsCubit>().load();
  }

  // Calculate totals.

  CartTotals? _getTotals(_CartDetailsState state) {
    final draft = state.draft;
    final remote = state.remoteCart;

    if (draft != null) {
      try {
        return CartCalculator.calculateDraft(draft);
      } on CartCalculationException {
        return null;
      }
    }

    if (remote != null) {
      return CartTotals(
        subtotalMinor: remote.totalMinor,
        discountMinor: remote.discountMinor,
        totalMinor: remote.discountedTotalMinor,
        totalProducts: remote.totalProducts,
        totalQuantity: remote.totalQuantity,
      );
    }

    return null;
  }

  String _errorMessage(
    AppLocalizations l10n,
    ApiErrorType? type,
  ) {
    return switch (type) {
      ApiErrorType.connection => l10n.connectionError,
      ApiErrorType.timeout => l10n.timeoutError,
      ApiErrorType.unauthorized => l10n.unauthorizedError,
      ApiErrorType.forbidden => l10n.forbiddenError,
      ApiErrorType.notFound => l10n.notFoundError,
      ApiErrorType.validation => l10n.validationError,
      ApiErrorType.rateLimited => l10n.rateLimitedError,
      ApiErrorType.server => l10n.serverError,
      ApiErrorType.badCertificate => l10n.badCertificateError,
      ApiErrorType.cancelled => l10n.cancelledError,
      _ => l10n.unknownError,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<InvoicesCubit, InvoicesState>(
      builder: (context, invoiceState) {
        return BlocBuilder<
            _CartDetailsCubit,
            _CartDetailsState>(
          builder: (context, state) {
            final isBusy = invoiceState.isBusy;

            return PopScope<dynamic>(
              canPop: !isBusy,

              child: Scaffold(
                appBar: AppBar(
                  title: Text(l10n.cartDetails),

                  actions: [
                    IconButton(
                      tooltip: l10n.refresh,

                      onPressed: isBusy ||
                              state.status ==
                                  _CartDetailsStatus.loading
                          ? null
                          : () => _refreshCart(context),

                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),

                body: Column(
                  children: [
                    if (isBusy)
                      const LinearProgressIndicator(),

                    Expanded(
                      child: _buildBody(
                        context,
                        state,
                      ),
                    ),
                  ],
                ),

                bottomNavigationBar: _buildActions(
                  context,
                  state,
                  isBusy,
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Bottom action buttons.

  Widget? _buildActions(
    BuildContext context,
    _CartDetailsState state,
    bool isBusy,
  ) {
    final l10n = AppLocalizations.of(context);

    if (state.status != _CartDetailsStatus.success) {
      return null;
    }

    final draft = state.draft;

    // Remote cart: copy to local draft.

    if (state.remoteCart != null) {
      return SafeArea(
        top: false,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: FilledButton.icon(
            onPressed: isBusy
                ? null
                : () => _openEditor(context, state),

            icon: const Icon(Icons.content_copy),

            label: Text(l10n.cartCopyToDraft),

            style: FilledButton.styleFrom(
              minimumSize: const Size(
                double.infinity,
                54,
              ),
            ),
          ),
        ),
      );
    }

    if (draft == null) return null;

    // Invoiced cart: open associated invoice.

    if (draft.isInvoiced) {
      final invoiceId = state.invoiceId;

      return SafeArea(
        top: false,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: FilledButton.icon(
            onPressed: isBusy
                ? null
                : invoiceId == null
                    ? () => _refreshCart(context)
                    : () {
                        Navigator.pushNamed<dynamic>(
                          context,
                          AppRoutes.invoiceDetails,
                          arguments: invoiceId,
                        );
                      },

            icon: Icon(
              invoiceId == null
                  ? Icons.refresh
                  : Icons.receipt_long_outlined,
            ),

            label: Text(
              invoiceId == null
                  ? l10n.retry
                  : l10n.cartViewInvoice,
            ),
          ),
        ),
      );
    }

    // Local draft: edit or create invoice.

    return SafeArea(
      top: false,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            OutlinedButton.icon(
              onPressed: isBusy
                  ? null
                  : () => _openEditor(context, state),

              icon: const Icon(Icons.edit_outlined),

              label: Text(l10n.cartEdit),
            ),

            const SizedBox(height: 8),

            FilledButton.icon(
              onPressed: isBusy ||
                      draft.id == null ||
                      draft.items.isEmpty
                  ? null
                  : () => _createInvoice(context, draft),

              icon: isBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.receipt_long_outlined,
                    ),

              label: Text(
                isBusy
                    ? l10n.cartCreatingInvoice
                    : l10n.cartCreateInvoice,
              ),

              style: FilledButton.styleFrom(
                minimumSize: const Size(
                  double.infinity,
                  54,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Screen body.

  Widget _buildBody(
    BuildContext context,
    _CartDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    if (state.status == _CartDetailsStatus.initial ||
        state.status == _CartDetailsStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state.status == _CartDetailsStatus.failure) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Icon(
                Icons.error_outline,
                color: colors.error,
                size: 56,
              ),

              const SizedBox(height: 16),

              Text(
                _errorMessage(l10n, state.errorType),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: () => _refreshCart(context),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    final draft = state.draft;
    final remote = state.remoteCart;

    if (draft == null && remote == null) {
      return Center(
        child: Text(l10n.noData),
      );
    }

    final items = draft?.items ?? remote!.items;

    final currencyCode =
        draft?.currencyCode ??
        remote?.currencyCode ??
        'USD';

    return RefreshIndicator(
      onRefresh: () => _refreshCart(context),

      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.all(16),

        children: [
          _buildHeader(context, state),

          // Remote cart warning.

          if (remote != null) ...[
            const SizedBox(height: 12),

            Card(
              color: colors.secondaryContainer,

              child: Padding(
                padding: const EdgeInsets.all(16),

                child: Text(
                  l10n.cartRemoteReadOnly,

                  style: TextStyle(
                    color: colors.onSecondaryContainer,
                  ),
                ),
              ),
            ),
          ],

          // Invoiced cart warning.

          if (draft?.isInvoiced == true) ...[
            const SizedBox(height: 12),

            Card(
              color: colors.primaryContainer,

              child: Padding(
                padding: const EdgeInsets.all(16),

                child: Text(
                  l10n.cartAlreadyInvoiced,

                  style: TextStyle(
                    color: colors.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ],

          if (state.invoiceLookupError != null) ...[
            const SizedBox(height: 12),

            Card(
              color: colors.errorContainer,

              child: Padding(
                padding: const EdgeInsets.all(16),

                child: Text(
                  _errorMessage(
                    l10n,
                    state.invoiceLookupError,
                  ),

                  style: TextStyle(
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),

          Text(
            l10n.products,

            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),

          const SizedBox(height: 12),

          if (items.isEmpty)
            Center(
              child: Text(l10n.noProductsFound),
            ),

          for (final item in items)
            CartItemTile(
              key: ValueKey(item.productKey),

              item: item,

              currencyCode: currencyCode,
            ),

          const SizedBox(height: 16),

          CartSummary(
            totals: _getTotals(state),
            currencyCode: currencyCode,
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // Cart information card.

  Widget _buildHeader(
    BuildContext context,
    _CartDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final draft = state.draft;
    final remote = state.remoteCart;

    final id = draft?.id ?? remote?.id;

    final customerName = state.customerName;

    final customer = customerName != null &&
            customerName.isNotEmpty
        ? customerName
        : remote != null
            ? '${l10n.cartCustomerId}: ${remote.userId}'
            : l10n.noData;

    final status = draft?.isInvoiced == true
        ? l10n.cartInvoiced
        : draft != null
            ? l10n.cartDraft
            : l10n.cartRemote;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,

          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,

                  backgroundColor:
                      colors.primaryContainer,

                  child: Icon(
                    Icons.shopping_cart_outlined,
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
                        '${l10n.cartNumber} #${id ?? '—'}',

                        style: theme.textTheme.titleLarge
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        status,

                        style: TextStyle(
                          color: colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 32),

            Row(
              children: [
                Icon(
                  Icons.person_outline,
                  color: colors.primary,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Text(
                        l10n.cartCustomer,
                        style: theme.textTheme.bodySmall,
                      ),

                      const SizedBox(height: 4),

                      Text(
                        customer,
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (draft != null) ...[
              const SizedBox(height: 16),

              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    color: colors.onSurfaceVariant,
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Text(
                      '${l10n.cartUpdatedAt}: '
                      '${DateFormat.yMMMd(
                        l10n.localeName,
                      ).add_jm().format(
                        draft.updatedAt.toLocal(),
                      )}',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}