import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/core/network/api_client.dart';
import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/l10n/app_localizations.dart';

import '../../data/dao/product_override_dao.dart';
import '../../data/datasources/products_remote_datasource.dart';
import '../../data/repositories/products_repository.dart';
import '../cubit/products_cubit.dart';
import '../cubit/products_state.dart';
import '../widgets/product_card.dart';
import '../widgets/product_filter.dart';
import '../widgets/product_sort.dart';

class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthCubit>().state;
    final l10n = AppLocalizations.of(context);

    if (authState is! AuthAuthenticated) {
      return Scaffold(
        body: Center(
          child: Text(l10n.sessionExpired),
        ),
      );
    }

    return BlocProvider(
      create: (context) {
        final repository = ProductsRepository(
          ProductsRemoteDataSource(
            context.read<ApiClient>().dio,
          ),
          ProductOverrideDao(
            context.read<AppDatabase>(),
          ),
          accountId: authState.user.id,
        );

        final cubit = ProductsCubit(repository);

        unawaited(cubit.initialize());

        return cubit;
      },
      child: const _ProductsView(),
    );
  }
}

class _ProductsView extends StatefulWidget {
  const _ProductsView();

  @override
  State<_ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<_ProductsView> {
  final TextEditingController _searchController =
      TextEditingController();

  final ScrollController _scrollController =
      ScrollController();

  @override
  void initState() {
    super.initState();

    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final cubit = context.read<ProductsCubit>();

    if (_scrollController.position.extentAfter < 400 &&
        cubit.state.loadMoreErrorType == null) {
      unawaited(cubit.loadMore());
    }
  }

  Future<void> _openProduct(String recordKey) async {
    FocusScope.of(context).unfocus();

    final changed = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.productDetails,
      arguments: recordKey,
    );

    if (!mounted) return;

    if (changed == true) {
      await context.read<ProductsCubit>().refresh();
    }
  }

  Future<void> _openAddProduct() async {
    FocusScope.of(context).unfocus();

    final changed = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.productForm,
    );

    if (!mounted) return;

    if (changed == true) {
      await context.read<ProductsCubit>().refresh();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ProductsCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.products),
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            onPressed: cubit.refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddProduct,
        icon: const Icon(Icons.add),
        label: Text(l10n.add),
      ),

      body: BlocBuilder<ProductsCubit, ProductsState>(
        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: cubit.refresh,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,

              slivers: [
                SliverToBoxAdapter(
                  child: _buildFilters(context, state),
                ),

                if (state.isRefreshing)
                  const SliverToBoxAdapter(
                    child: LinearProgressIndicator(),
                  ),

                if (state.status == ProductsStatus.initial ||
                    state.status == ProductsStatus.loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (state.status == ProductsStatus.failure)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildError(
                      context,
                      state.errorType,
                      cubit.loadProducts,
                    ),
                  )
                else if (state.products.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmpty(context),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: _buildResultsCount(context, state),
                  ),

                  if (state.errorType != null)
                    SliverToBoxAdapter(
                      child: _buildError(
                        context,
                        state.errorType,
                        cubit.refresh,
                      ),
                    ),

                  _buildProductsList(context, state),

                  SliverToBoxAdapter(
                    child: _buildFooter(context, state),
                  ),
                ],

                const SliverToBoxAdapter(
                  child: SizedBox(height: 96),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilters(
    BuildContext context,
    ProductsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ProductsCubit>();

    final hasFilters = state.query.isNotEmpty ||
        state.category.isNotEmpty ||
        state.sort != ProductSort.none;

    final filter = ProductFilter(
      categories: state.categories,
      selectedCategory: state.category,
      enabled:
          state.categoriesStatus == ProductsStatus.success ||
              state.categories.isNotEmpty,
      onChanged: cubit.setCategory,
    );

    final sort = ProductSortSelector(
      selectedSort: state.sort,
      onChanged: cubit.setSort,
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            onChanged: cubit.onSearchChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) {
              unawaited(cubit.loadProducts());
            },
            decoration: InputDecoration(
              hintText: l10n.search,
              prefixIcon: const Icon(Icons.search_rounded),
              border: const OutlineInputBorder(),
              suffixIcon: state.query.isNotEmpty
                  ? IconButton(
                      tooltip: l10n.clearSearch,
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        cubit.onSearchChanged('');
                      },
                    )
                  : null,
            ),
          ),

          const SizedBox(height: 12),

          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 650) {
                return Row(
                  children: [
                    Expanded(child: filter),
                    const SizedBox(width: 12),
                    Expanded(child: sort),
                  ],
                );
              }

              return Column(
                children: [
                  filter,
                  const SizedBox(height: 12),
                  sort,
                ],
              );
            },
          ),

          if (state.categoriesStatus == ProductsStatus.loading)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),

          if (state.categoriesStatus == ProductsStatus.failure)
            _buildError(
              context,
              state.categoriesErrorType,
              cubit.loadCategories,
            ),

          if (hasFilters)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () {
                  _searchController.clear();
                  unawaited(cubit.clearFilters());
                },
                icon: const Icon(Icons.clear_all),
                label: Text(l10n.clearProductFilters),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildResultsCount(
    BuildContext context,
    ProductsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final locale = Localizations.localeOf(context).toString();

    final total = NumberFormat.decimalPattern(
      locale,
    ).format(state.total);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Text(
        '${l10n.productResults}: $total',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }

  Widget _buildProductsList(
    BuildContext context,
    ProductsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final categoryNames = {
      for (final category in state.categories)
        category.slug: category.name,
    };

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final product = state.products[index];

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ProductCard(
                key: ValueKey(product.recordKey),
                product: product,
                categoryName: productCategoryLabel(
                  l10n,
                  product.category,
                  fallback: categoryNames[product.category],
                ),
                onTap: () {
                  unawaited(_openProduct(product.recordKey));
                },
              ),
            );
          },
          childCount: state.products.length,
        ),
      ),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    ProductsState state,
  ) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ProductsCubit>();

    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (state.loadMoreErrorType != null) {
      return _buildError(
        context,
        state.loadMoreErrorType,
        cubit.loadMore,
      );
    }

    if (state.hasMore) {
      return Center(
        child: TextButton(
          onPressed: state.isRefreshing ? null : cubit.loadMore,
          child: Text(l10n.loadMoreProducts),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildEmpty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 72,
            color: colors.onSurfaceVariant,
          ),

          const SizedBox(height: 16),

          Text(
            l10n.noProductsFound,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildError(
    BuildContext context,
    ApiErrorType? errorType,
    VoidCallback onRetry,
  ) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _errorMessage(l10n, errorType),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 8),

            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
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
}