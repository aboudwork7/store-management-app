import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/l10n/app_localizations.dart';
import 'package:store/features/users/data/models/user_model.dart';

import '../../data/repositories/carts_repository.dart';
import '../cubit/cart_editor_cubit.dart';
import '../cubit/cart_editor_state.dart';

class CustomerSelector extends StatelessWidget {
  final CartsRepository repository;

  const CustomerSelector({
    super.key,
    required this.repository,
  });

  Future<void> _selectCustomer(
    BuildContext context,
  ) async {
    final l10n = AppLocalizations.of(context);
    final editor = context.read<CartEditorCubit>();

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
          leading: CircleAvatar(
            child: const Icon(Icons.person_outline),
          ),
          title: Text(user.fullName),
          subtitle: Text(
            user.email.isEmpty
                ? user.username
                : user.email,
          ),
          onTap: select,
        );
      },
    );

    if (!context.mounted || editor.isClosed) return;

    if (customer != null) {
      editor.selectCustomer(customer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<CartEditorCubit, CartEditorState>(
      builder: (context, state) {
        final customerName =
            state.draft?.customerName ?? '';

        final hasCustomer = customerName.isNotEmpty;

        return Card(
          child: ListTile(
            enabled: state.canEdit,

            leading: const CircleAvatar(
              child: Icon(Icons.person_outline),
            ),

            title: Text(l10n.cartCustomer),

            subtitle: Text(
              hasCustomer
                  ? customerName
                  : l10n.cartSelectCustomer,
            ),

            trailing: hasCustomer && state.canEdit
                ? IconButton(
                    tooltip: l10n.cartClearCustomer,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      context
                          .read<CartEditorCubit>()
                          .clearCustomer();
                    },
                  )
                : const Icon(
                    Icons.keyboard_arrow_down,
                  ),

            onTap: state.canEdit
                ? () => _selectCustomer(context)
                : null,
          ),
        );
      },
    );
  }
}

// Shared picker

typedef CartPickerPage<T> = ({
  List<T> items,
  int nextSkip,
  bool hasMore,
});

typedef CartPickerLoader<T> =
    Future<CartPickerPage<T>> Function(
  String query,
  int skip,
  CancelToken cancelToken,
);

Future<T?> showCartPicker<T extends Object>({
  required BuildContext context,
  required String title,
  required String emptyMessage,
  required String loadMoreLabel,
  required CartPickerLoader<T> loader,
  required String Function(T) keyOf,
  required Widget Function(
    BuildContext context,
    T item,
    VoidCallback select,
  ) itemBuilder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,

    builder: (context) {
      return BlocProvider(
        create: (_) => _CartPickerCubit<T>(
          loader,
          keyOf,
        )..loadInitial(),

        child: _CartPickerSheet<T>(
          title: title,
          emptyMessage: emptyMessage,
          loadMoreLabel: loadMoreLabel,
          itemBuilder: itemBuilder,
        ),
      );
    },
  );
}

// Picker state

class _CartPickerState<T> {
  final List<T> items;
  final String query;
  final int nextSkip;

  final bool loading;
  final bool failed;
  final bool hasMore;

  const _CartPickerState({
    this.items = const [],
    this.query = '',
    this.nextSkip = 0,
    this.loading = false,
    this.failed = false,
    this.hasMore = false,
  });
}

// Picker Cubit

class _CartPickerCubit<T>
    extends Cubit<_CartPickerState<T>> {
  final CartPickerLoader<T> _loader;
  final String Function(T) _keyOf;

  Timer? _debounce;
  CancelToken? _cancelToken;

  _CartPickerCubit(
    this._loader,
    this._keyOf,
  ) : super(_CartPickerState<T>());

  void loadInitial() {
    unawaited(_fetch(reset: true));
  }

  void search(String value) {
    final query = value.trim();

    if (query == state.query || isClosed) return;

    _cancelPending();

    emit(
      _CartPickerState<T>(
        query: query,
        loading: true,
      ),
    );

    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(_fetch(reset: true)),
    );
  }

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;

    await _fetch(reset: false);
  }

  Future<void> retry() async {
    if (state.loading) return;

    await _fetch(
      reset: state.items.isEmpty,
    );
  }

  Future<void> _fetch({
    required bool reset,
  }) async {
    if (isClosed) return;

    _cancelPending();

    final token = CancelToken();
    _cancelToken = token;

    final query = state.query;
    final skip = reset ? 0 : state.nextSkip;

    final existingItems =
        reset ? <T>[] : state.items;

    final previousHasMore = state.hasMore;

    emit(
      _CartPickerState<T>(
        items: existingItems,
        query: query,
        nextSkip: skip,
        loading: true,
        hasMore: previousHasMore,
      ),
    );

    try {
      final page = await _loader(
        query,
        skip,
        token,
      );

      if (isClosed ||
          token.isCancelled ||
          _cancelToken != token) {
        return;
      }

      final mergedItems = <String, T>{
        for (final item in existingItems)
          _keyOf(item): item,

        for (final item in page.items)
          _keyOf(item): item,
      };

      emit(
        _CartPickerState<T>(
          items: List.unmodifiable(
            mergedItems.values,
          ),
          query: query,
          nextSkip: page.nextSkip,
          hasMore:
              page.hasMore && page.nextSkip > skip,
        ),
      );
    } catch (_) {
      if (isClosed ||
          token.isCancelled ||
          _cancelToken != token) {
        return;
      }

      emit(
        _CartPickerState<T>(
          items: existingItems,
          query: query,
          nextSkip: skip,
          failed: true,
          hasMore: previousHasMore,
        ),
      );
    }
  }

  void _cancelPending() {
    _debounce?.cancel();
    _debounce = null;

    _cancelToken?.cancel();
    _cancelToken = null;
  }

  @override
  Future<void> close() {
    _cancelPending();

    return super.close();
  }
}

// Picker interface

class _CartPickerSheet<T extends Object>
    extends StatelessWidget {
  final String title;
  final String emptyMessage;
  final String loadMoreLabel;

  final Widget Function(
    BuildContext context,
    T item,
    VoidCallback select,
  ) itemBuilder;

  const _CartPickerSheet({
    required this.title,
    required this.emptyMessage,
    required this.loadMoreLabel,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<_CartPickerCubit<T>>();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),

      child: FractionallySizedBox(
        heightFactor: 0.85,

        child: SafeArea(
          top: false,

          child: Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge,
                      ),
                    ),

                    IconButton(
                      tooltip: l10n.close,
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                TextField(
                  onChanged: cubit.search,
                  decoration: InputDecoration(
                    hintText: l10n.search,
                    prefixIcon:
                        const Icon(Icons.search),

                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(16),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Expanded(
                  child: BlocBuilder<
                      _CartPickerCubit<T>,
                      _CartPickerState<T>>(
                    builder: (context, state) {
                      if (state.loading &&
                          state.items.isEmpty) {
                        return const Center(
                          child:
                              CircularProgressIndicator(),
                        );
                      }

                      if (state.failed &&
                          state.items.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize:
                                MainAxisSize.min,
                            children: [
                              Text(l10n.unknownError),

                              const SizedBox(height: 8),

                              FilledButton(
                                onPressed: cubit.retry,
                                child: Text(l10n.retry),
                              ),
                            ],
                          ),
                        );
                      }

                      if (state.items.isEmpty &&
                          !state.hasMore) {
                        return Center(
                          child: Text(emptyMessage),
                        );
                      }

                      return ListView.builder(
                        itemCount:
                            state.items.length + 1,

                        itemBuilder: (context, index) {
                          if (index ==
                              state.items.length) {
                            if (state.loading) {
                              return const Padding(
                                padding:
                                    EdgeInsets.all(16),
                                child: Center(
                                  child:
                                      CircularProgressIndicator(),
                                ),
                              );
                            }

                            if (state.failed) {
                              return TextButton(
                                onPressed: cubit.retry,
                                child: Text(l10n.retry),
                              );
                            }

                            if (state.hasMore) {
                              return TextButton(
                                onPressed: cubit.loadMore,
                                child: Text(
                                  loadMoreLabel,
                                ),
                              );
                            }

                            return const SizedBox.shrink();
                          }

                          final item = state.items[index];

                          return itemBuilder(
                            context,
                            item,
                            () => Navigator.pop<T>(
                              context,
                              item,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}