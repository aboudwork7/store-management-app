import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import '../../data/models/cart_model.dart';
import '../../data/repositories/carts_repository.dart';
import '../../domain/cart_validator.dart';

import '../cubit/cart_editor_cubit.dart';
import '../cubit/cart_editor_state.dart';

import '../widgets/customer_selector.dart';
import '../widgets/product_selector.dart';
import '../widgets/cart_item_tile.dart';
import '../widgets/cart_summary.dart';

class CartEditorScreen extends StatelessWidget {
  final CartsRepository repository;
  final int? cartId;
  final CartModel? remoteCart;

  const CartEditorScreen({
    super.key,
    required this.repository,
    this.cartId,
    this.remoteCart,
  }) : assert(cartId == null || remoteCart == null);

  Future<void> _initialize(
    CartEditorCubit cubit,
  ) async {
    if (cartId != null) {
      await cubit.loadDraft(cartId!);
    } else if (remoteCart != null) {
      await cubit.initializeFromRemoteCart(
        remoteCart!,
      );
    } else {
      await cubit.initializeNew();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final cubit = CartEditorCubit(repository);

        unawaited(_initialize(cubit));

        return cubit;
      },

      child: _CartEditorView(
        repository: repository,
        initialize: _initialize,
        editingExisting: cartId != null,
      ),
    );
  }
}

class _CartEditorView extends StatefulWidget {
  final CartsRepository repository;

  final Future<void> Function(
    CartEditorCubit cubit,
  ) initialize;

  final bool editingExisting;

  const _CartEditorView({
    required this.repository,
    required this.initialize,
    required this.editingExisting,
  });

  @override
  State<_CartEditorView> createState() =>
      _CartEditorViewState();
}

class _CartEditorViewState
    extends State<_CartEditorView> {
  bool _leaving = false;
  bool _confirmingExit = false;

  // Navigation

  void _finish(bool result) {
    if (!mounted || _leaving) return;

    setState(() {
      _leaving = true;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      Navigator.of(context).pop<dynamic>(result);
    });
  }

  Future<void> _confirmExit() async {
    if (_leaving || _confirmingExit) return;

    final state = context.read<CartEditorCubit>().state;

    if (state.isSaving) return;

    if (!state.isDirty) {
      _finish(false);
      return;
    }

    final l10n = AppLocalizations.of(context);

    _confirmingExit = true;

    try {
      final confirmed = await showDialog<bool>(
        context: context,

        builder: (context) {
          return AlertDialog(
            title: Text(l10n.cartDiscardTitle),

            content: Text(
              l10n.cartDiscardMessage,
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context, false);
                },

                child: Text(l10n.cancel),
              ),

              FilledButton(
                onPressed: () {
                  Navigator.pop(context, true);
                },

                child: Text(l10n.cartDiscard),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      if (confirmed == true) {
        _finish(false);
      }
    } finally {
      _confirmingExit = false;
    }
  }

  // API errors

  String _apiErrorMessage(
    AppLocalizations l10n,
    ApiErrorType? type,
  ) {
    return switch (type) {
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

  // Validation messages

  String _validationMessage(
    AppLocalizations l10n,
    CartValidationIssue issue,
  ) {
    return switch (issue) {
      CartValidationIssue.customerRequired =>
        l10n.cartCustomerRequired,

      CartValidationIssue.itemsRequired =>
        l10n.cartItemsRequired,

      CartValidationIssue.insufficientStock =>
        l10n.cartInsufficientStock,

      CartValidationIssue.invalidDiscount =>
        l10n.cartInvalidDiscount,

      CartValidationIssue.invalidQuantity =>
        l10n.cartInvalidQuantity,

      CartValidationIssue.amountTooLarge =>
        l10n.cartTotalsUnavailable,

      CartValidationIssue.alreadyInvoiced =>
        l10n.cartAlreadyInvoiced,

      _ => l10n.validationError,
    };
  }

  // SnackBar

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    final colors = Theme.of(context).colorScheme;

    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,

          style: TextStyle(
            color: isError
                ? colors.onError
                : colors.onPrimary,
          ),
        ),

        backgroundColor: isError
            ? colors.error
            : colors.primary,
      ),
    );
  }

  // Main screen

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<
        CartEditorCubit,
        CartEditorState>(
      listenWhen: (previous, current) {
        return previous.saveStatus !=
                current.saveStatus ||
            previous.actionIssue !=
                current.actionIssue;
      },

      listener: (context, state) {
        if (state.isSaved) {
          _showMessage(l10n.cartSaved);

          _finish(true);

          return;
        }

        if (state.actionIssue != null) {
          _showMessage(
            _validationMessage(
              l10n,
              state.actionIssue!,
            ),

            isError: true,
          );

          context
              .read<CartEditorCubit>()
              .clearActionIssue();

          return;
        }

        if (state.saveStatus ==
            CartSaveStatus.failure) {
          _showMessage(
            _apiErrorMessage(
              l10n,
              state.saveErrorType,
            ),

            isError: true,
          );
        }
      },

      builder: (context, state) {
        final draft = state.draft;

        final ready =
            state.status == CartEditorStatus.ready &&
                draft != null;

        return PopScope<dynamic>(
          canPop: _leaving ||
              (!state.isDirty && !state.isSaving),

          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) {
              unawaited(_confirmExit());
            }
          },

          child: Scaffold(
            appBar: AppBar(
              title: Text(
                widget.editingExisting
                    ? l10n.cartEdit
                    : l10n.cartCreate,
              ),
            ),

            body: _buildBody(
              context,
              state,
            ),

            bottomNavigationBar:
                ready && !draft.isInvoiced
                    ? _buildSaveButton(
                        context,
                        state,
                      )
                    : null,
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    CartEditorState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final cubit = context.read<CartEditorCubit>();

    if (state.status == CartEditorStatus.initial ||
        state.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state.status == CartEditorStatus.failure) {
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
                _apiErrorMessage(
                  l10n,
                  state.errorType,
                ),

                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: () {
                  unawaited(
                    widget.initialize(cubit),
                  );
                },

                icon: const Icon(Icons.refresh),

                label: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    final draft = state.draft;

    if (draft == null) {
      return Center(
        child: Text(l10n.noData),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),

      children: [
        // Invoiced cart warning

        if (draft.isInvoiced) ...[
          Card(
            color: colors.secondaryContainer,

            child: Padding(
              padding: const EdgeInsets.all(16),

              child: Text(
                l10n.cartAlreadyInvoiced,

                style: TextStyle(
                  color: colors.onSecondaryContainer,
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),
        ],

        // Customer

        CustomerSelector(
          repository: widget.repository,
        ),

        const SizedBox(height: 24),

        // Products header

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

        // Product selector

        if (!draft.isInvoiced) ...[
          ProductSelector(
            repository: widget.repository,
          ),

          const SizedBox(height: 12),
        ],

        // Empty cart

        if (draft.items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),

            child: Column(
              children: [
                Icon(
                  Icons.shopping_cart_outlined,
                  size: 48,
                  color: colors.onSurfaceVariant,
                ),

                const SizedBox(height: 12),

                Text(l10n.cartItemsRequired),
              ],
            ),
          ),

        // Cart items

        for (final item in draft.items)
          CartItemTile(
            key: ValueKey(item.productKey),

            item: item,

            currencyCode: draft.currencyCode,

            availableStock:
                state.availableStock[item.productKey],

            onQuantityChanged: state.canEdit
                ? (quantity) {
                    cubit.setQuantity(
                      item.productKey,
                      quantity,
                    );
                  }
                : null,

            onRemove: state.canEdit
                ? () {
                    cubit.removeItem(
                      item.productKey,
                    );
                  }
                : null,
          ),

        // Stock information

        if (!draft.isInvoiced &&
            draft.items.isNotEmpty) ...[
          const SizedBox(height: 8),

          _buildStockSection(
            context,
            state,
          ),
        ],

        const SizedBox(height: 16),

        // Cart summary

        CartSummary(
          totals: state.totals,

          currencyCode: draft.currencyCode,

          discount: draft.discount,

          onDiscountChanged: state.canEdit
              ? cubit.setDiscount
              : null,
        ),

        // Validation

        if (!draft.isInvoiced &&
            state.validationIssues.isNotEmpty) ...[
          const SizedBox(height: 16),

          _buildValidationSection(
            context,
            state,
          ),
        ],

        const SizedBox(height: 12),
      ],
    );
  }

  // Stock section

  Widget _buildStockSection(
    BuildContext context,
    CartEditorState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final cubit = context.read<CartEditorCubit>();

    final hasUnknownStock =
        state.draft!.items.any(
      (item) => !state.availableStock.containsKey(
        item.productKey,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        OutlinedButton.icon(
          onPressed:
              state.canEdit && !state.isCheckingStock
                  ? () {
                      unawaited(cubit.refreshStock());
                    }
                  : null,

          icon: state.isCheckingStock
              ? const SizedBox(
                  width: 18,
                  height: 18,

                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.inventory_2_outlined),

          label: Text(
            state.isCheckingStock
                ? l10n.loading
                : l10n.cartCheckStock,
          ),
        ),

        if (state.stockErrorType != null) ...[
          const SizedBox(height: 8),

          Text(
            l10n.cartStockCheckFailed,

            style: TextStyle(
              color: colors.error,
            ),
          ),
        ] else if (hasUnknownStock &&
            !state.isCheckingStock) ...[
          const SizedBox(height: 8),

          Text(
            l10n.cartStockUnknown,

            style: TextStyle(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  // Validation section

  Widget _buildValidationSection(
    BuildContext context,
    CartEditorState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    final messages = state.validationIssues
        .map(
          (issue) => _validationMessage(
            l10n,
            issue,
          ),
        )
        .toSet();

    return Card(
      color: colors.errorContainer,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: colors.onErrorContainer,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    l10n.cartValidationTitle,

                    style: TextStyle(
                      color: colors.onErrorContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            for (final message in messages)
              Padding(
                padding: const EdgeInsets.only(
                  bottom: 6,
                ),

                child: Text(
                  '• $message',

                  style: TextStyle(
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Save button

  Widget _buildSaveButton(
    BuildContext context,
    CartEditorState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final cubit = context.read<CartEditorCubit>();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: FilledButton.icon(
          onPressed: state.canSave && !_leaving
              ? () async {
                  await cubit.saveDraft();
                }
              : null,

          icon: state.isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,

                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.save_outlined),

          label: Text(
            state.isSaving
                ? l10n.cartSaving
                : l10n.cartSaveDraft,
          ),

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
}