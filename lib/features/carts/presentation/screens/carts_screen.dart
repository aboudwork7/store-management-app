import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/users/data/models/user_model.dart';

import '../../data/models/cart_draft_model.dart';
import '../../data/repositories/carts_repository.dart';

import '../cubit/carts_cubit.dart';
import '../cubit/carts_state.dart';

import '../widgets/cart_card.dart';
import '../widgets/customer_selector.dart';

class CartsScreen extends StatelessWidget {
  final CartsRepository repository;

  const CartsScreen({
    super.key,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CartsCubit(repository)
        ..initialize(),

      child: DefaultTabController(
        length: 2,

        child: _CartsView(
          repository: repository,
        ),
      ),
    );
  }
}

class _CartsView extends StatelessWidget {
  final CartsRepository repository;

  const _CartsView({
    required this.repository,
  });

  // Create cart

  Future<void> _createCart(
    BuildContext context,
  ) async {
    final cubit = context.read<CartsCubit>();

    final result = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.cartEditor,
    );

    if (!context.mounted || cubit.isClosed) return;

    if (result == true) {
      DefaultTabController.of(context).animateTo(1);

      await cubit.refreshDrafts();
    }
  }

  // Cart details

  Future<void> _openDetails(
    BuildContext context,
    String recordKey,
  ) async {
    final cubit = context.read<CartsCubit>();

    final result = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.cartDetails,

      arguments: recordKey,
    );

    if (!context.mounted || cubit.isClosed) return;

    if (result == true) {
      await cubit.refreshDrafts();
    }
  }

  // Customer filter

  Future<void> _selectRemoteCustomer(
    BuildContext context,
  ) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CartsCubit>();

    final customer = await showCartPicker<UserModel>(
      context: context,

      title: l10n.cartSelectCustomer,
      emptyMessage: l10n.noUsersFound,
      loadMoreLabel: l10n.loadMoreUsers,

      keyOf: (user) => user.recordKey,

      loader: (query, skip, token) async {
        final page = await repository.fetchCustomers(
          query: query,
          skip: skip,
          limit: 20,
          cancelToken: token,
        );

        return (
          items: page.users,
          nextSkip: page.nextSkip,
          hasMore: page.hasMore,
        );
      },

      itemBuilder: (context, user, select) {
        return ListTile(
          enabled: user.remoteId != null,

          leading: const CircleAvatar(
            child: Icon(Icons.person_outline),
          ),

          title: Text(user.fullName),

          subtitle: Text(user.email),

          onTap: user.remoteId != null
              ? select
              : null,
        );
      },
    );

    if (!context.mounted || cubit.isClosed) return;

    final userId = customer?.remoteId;

    if (userId != null) {
      cubit.setRemoteUserFilter(userId);
    }
  }

  // Delete draft

  Future<void> _confirmDelete(
    BuildContext context,
    int cartId,
  ) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CartsCubit>();

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (context) {
        return AlertDialog(
          title: Text(l10n.delete),

          content: Text(
            l10n.cartConfirmDelete,
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },

              child: Text(l10n.cancel),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor:
                    Theme.of(context).colorScheme.error,

                foregroundColor:
                    Theme.of(context).colorScheme.onError,
              ),

              onPressed: () {
                Navigator.pop(context, true);
              },

              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );

    if (!context.mounted || cubit.isClosed) return;

    if (confirmed == true) {
      await cubit.deleteDraft(cartId);
    }
  }

  // Error messages

  String _errorMessage(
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

  // Main screen

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CartsCubit>();

    return BlocConsumer<CartsCubit, CartsState>(
      listenWhen: (previous, current) {
        return previous.deleteErrorType !=
                current.deleteErrorType ||
            previous.deleteErrorId !=
                current.deleteErrorId;
      },

      listener: (context, state) {
        if (state.deleteErrorType != null) {
          final colors = Theme.of(context).colorScheme;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _errorMessage(
                  l10n,
                  state.deleteErrorType,
                ),

                style: TextStyle(
                  color: colors.onError,
                ),
              ),

              backgroundColor: colors.error,
            ),
          );

          cubit.clearDeleteError();
        }
      },

      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.carts),

            actions: [
              IconButton(
                tooltip: l10n.refresh,

                onPressed: () {
                  cubit.refreshAll();
                },

                icon: const Icon(Icons.refresh),
              ),
            ],

            bottom: TabBar(
              tabs: [
                Tab(
                  icon: const Icon(
                    Icons.cloud_outlined,
                  ),

                  text: l10n.cartRemoteTab,
                ),

                Tab(
                  icon: const Icon(
                    Icons.storage_outlined,
                  ),

                  text: l10n.cartLocalTab,
                ),
              ],
            ),
          ),

          body: TabBarView(
            children: [
              _buildRemoteTab(
                context,
                state,
              ),

              _buildDraftsTab(
                context,
                state,
              ),
            ],
          ),

          floatingActionButton:
              FloatingActionButton.extended(
            onPressed: () {
              _createCart(context);
            },

            icon: const Icon(
              Icons.add_shopping_cart,
            ),

            label: Text(l10n.cartCreate),
          ),
        );
      },
    );
  }

  // Remote carts tab

  Widget _buildRemoteTab(
    BuildContext context,
    CartsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CartsCubit>();

    return RefreshIndicator(
      onRefresh: cubit.refreshRemote,

      child: ListView.builder(
        key: const PageStorageKey(
          'remote_carts',
        ),

        physics:
            const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          100,
        ),

        itemCount: state.remoteCarts.length + 2,

        itemBuilder: (context, index) {
          // Filter header

          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(
                bottom: 16,
              ),

              child: Column(
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.filter_list,
                      ),

                      title: Text(
                        l10n.cartFilterCustomer,
                      ),

                      subtitle: Text(
                        state.remoteUserId == null
                            ? l10n.cartAllCustomers
                            : '${l10n.cartCustomerId}: '
                                '${state.remoteUserId}',
                      ),

                      trailing:
                          state.remoteUserId != null
                              ? IconButton(
                                  tooltip: l10n.cancel,

                                  icon: const Icon(
                                    Icons.close,
                                  ),

                                  onPressed: () {
                                    cubit.setRemoteUserFilter(
                                      null,
                                    );
                                  },
                                )
                              : const Icon(
                                  Icons.keyboard_arrow_down,
                                ),

                      onTap: () {
                        _selectRemoteCustomer(context);
                      },
                    ),
                  ),

                  if (state.isRefreshingRemote)
                    const LinearProgressIndicator(),
                ],
              ),
            );
          }

          // Footer

          if (index ==
              state.remoteCarts.length + 1) {
            return _buildRemoteFooter(
              context,
              state,
            );
          }

          final cart =
              state.remoteCarts[index - 1];

          return CartCard.remote(
            key: ValueKey(cart.recordKey),

            cart: cart,

            onTap: () {
              _openDetails(
                context,
                cart.recordKey,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildRemoteFooter(
    BuildContext context,
    CartsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CartsCubit>();

    if (state.remoteStatus == CartsStatus.initial ||
        state.remoteStatus == CartsStatus.loading ||
        state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(24),

        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (state.remoteStatus == CartsStatus.failure) {
      return _StatusMessage(
        icon: Icons.error_outline,

        message: _errorMessage(
          l10n,
          state.remoteErrorType,
        ),

        actionLabel: l10n.retry,

        onAction: () {
          cubit.refreshRemote();
        },
      );
    }

    if (state.loadMoreErrorType != null) {
      return _StatusMessage(
        icon: Icons.error_outline,

        message: _errorMessage(
          l10n,
          state.loadMoreErrorType,
        ),

        actionLabel: l10n.retry,

        onAction: () {
          cubit.loadMoreRemote();
        },
      );
    }

    if (state.hasMore) {
      return Padding(
        padding: const EdgeInsets.all(12),

        child: OutlinedButton(
          onPressed: () {
            cubit.loadMoreRemote();
          },

          child: Text(l10n.cartLoadMore),
        ),
      );
    }

    if (state.remoteCarts.isEmpty) {
      return _StatusMessage(
        icon: Icons.shopping_cart_outlined,

        message: l10n.cartNoRemote,
      );
    }

    return const SizedBox.shrink();
  }

  // Local drafts tab

  Widget _buildDraftsTab(
    BuildContext context,
    CartsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CartsCubit>();

    return RefreshIndicator(
      onRefresh: cubit.refreshDrafts,

      child: ListView.builder(
        key: const PageStorageKey(
          'local_carts',
        ),

        physics:
            const AlwaysScrollableScrollPhysics(),

        padding: const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          100,
        ),

        itemCount: state.drafts.length + 2,

        itemBuilder: (context, index) {
          // Local cart filters

          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(
                bottom: 16,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,

                    children: [
                      ChoiceChip(
                        label: Text(
                          l10n.cartAllDrafts,
                        ),

                        selected:
                            state.draftFilter == null,

                        onSelected: (selected) {
                          if (selected) {
                            cubit.setDraftFilter(null);
                          }
                        },
                      ),

                      ChoiceChip(
                        label: Text(l10n.cartDraft),

                        selected:
                            state.draftFilter ==
                                CartDraftStatus.draft,

                        onSelected: (selected) {
                          if (selected) {
                            cubit.setDraftFilter(
                              CartDraftStatus.draft,
                            );
                          }
                        },
                      ),

                      ChoiceChip(
                        label: Text(l10n.cartInvoiced),

                        selected:
                            state.draftFilter ==
                                CartDraftStatus.invoiced,

                        onSelected: (selected) {
                          if (selected) {
                            cubit.setDraftFilter(
                              CartDraftStatus.invoiced,
                            );
                          }
                        },
                      ),
                    ],
                  ),

                  if (state.isRefreshingDrafts) ...[
                    const SizedBox(height: 12),

                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            );
          }

          // Footer

          if (index == state.drafts.length + 1) {
            return _buildDraftsFooter(
              context,
              state,
            );
          }

          final draft = state.drafts[index - 1];

          final id = draft.id;

          return CartCard.draft(
            key: ValueKey(draft.recordKey),

            cart: draft,

            isDeleting: id != null &&
                state.isDeletingDraft(id),

            onTap: () {
              if (id != null) {
                _openDetails(
                  context,
                  'local:$id',
                );
              }
            },

            onDelete:
                id != null && !draft.isInvoiced
                    ? () {
                        _confirmDelete(
                          context,
                          id,
                        );
                      }
                    : null,
          );
        },
      ),
    );
  }

  Widget _buildDraftsFooter(
    BuildContext context,
    CartsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CartsCubit>();

    if (state.draftsStatus == CartsStatus.initial ||
        state.draftsStatus == CartsStatus.loading) {
      return const Padding(
        padding: EdgeInsets.all(24),

        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (state.draftsStatus == CartsStatus.failure) {
      return _StatusMessage(
        icon: Icons.error_outline,

        message: _errorMessage(
          l10n,
          state.draftsErrorType,
        ),

        actionLabel: l10n.retry,

        onAction: () {
          cubit.refreshDrafts();
        },
      );
    }

    if (state.drafts.isEmpty) {
      return _StatusMessage(
        icon: Icons.shopping_bag_outlined,

        message: l10n.cartNoDrafts,
      );
    }

    return const SizedBox.shrink();
  }
}

// Shared status widget

class _StatusMessage extends StatelessWidget {
  final IconData icon;
  final String message;

  final String? actionLabel;
  final VoidCallback? onAction;

  const _StatusMessage({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 40,
        horizontal: 16,
      ),

      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(
            icon,
            size: 56,
            color: colors.onSurfaceVariant,
          ),

          const SizedBox(height: 16),

          Text(
            message,
            textAlign: TextAlign.center,
          ),

          if (actionLabel != null &&
              onAction != null) ...[
            const SizedBox(height: 16),

            FilledButton(
              onPressed: onAction,

              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}