import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import '../../../products/presentation/widgets/product_card.dart';
import '../../../products/presentation/widgets/product_filter.dart';
import '../cubit/favorites_cubit.dart';
import '../cubit/favorites_state.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() =>
      _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();

    unawaited(
      context.read<FavoritesCubit>().loadFavorites(),
    );
  }

  Future<void> _openProduct(String recordKey) async {
    final changed = await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.productDetails,
      arguments: recordKey,
    );

    if (!mounted) return;

    if (changed == true) {
      await context.read<FavoritesCubit>().loadFavorites();
    }
  }

  Future<void> _removeMissingProducts() async {
    final cubit = context.read<FavoritesCubit>();

    final missingKeys =
        cubit.state.missingKeys.toList();

    for (final key in missingKeys) {
      await cubit.removeFavorite(key);

      if (!mounted) return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<FavoritesCubit>();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.favorites),
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            onPressed: cubit.loadFavorites,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),

      body: BlocConsumer<FavoritesCubit, FavoritesState>(
        listenWhen: (previous, current) {
          return current.mutationErrorType != null &&
              (previous.mutationErrorType !=
                      current.mutationErrorType ||
                  previous.mutationErrorKey !=
                      current.mutationErrorKey);
        },

        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _errorMessage(
                  l10n,
                  state.mutationErrorType,
                ),
              ),
            ),
          );

          cubit.clearMutationError();
        },

        builder: (context, state) {
          return RefreshIndicator(
            onRefresh: cubit.loadFavorites,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: _buildSlivers(context, state),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildSlivers(
    BuildContext context,
    FavoritesState state,
  ) {
    final cubit = context.read<FavoritesCubit>();

    if (state.keysStatus == FavoritesStatus.initial ||
        state.keysStatus == FavoritesStatus.loading) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ];
    }

    if (state.keysStatus == FavoritesStatus.failure) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildError(
            context,
            state.keysErrorType,
            cubit.loadFavorites,
          ),
        ),
      ];
    }

    if (state.favoriteKeys.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildEmpty(context),
        ),
      ];
    }

    if (state.products.isEmpty &&
        (state.productsStatus == FavoritesStatus.initial ||
            state.productsStatus == FavoritesStatus.loading)) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ];
    }

    final l10n = AppLocalizations.of(context);

    return [
      SliverToBoxAdapter(
        child: _buildCount(context, state),
      ),

      if (state.productsStatus == FavoritesStatus.loading)
        const SliverToBoxAdapter(
          child: LinearProgressIndicator(),
        ),

      if (state.productsStatus == FavoritesStatus.failure ||
          state.hasPartialError)
        SliverToBoxAdapter(
          child: _buildError(
            context,
            state.productsErrorType,
            cubit.loadFavorites,
          ),
        ),

      if (state.missingKeys.isNotEmpty)
        SliverToBoxAdapter(
          child: _buildMissingProducts(context, state),
        ),

      SliverPadding(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
        ),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final product = state.products[index];

              return Padding(
                padding: const EdgeInsets.only(
                  bottom: 10,
                ),
                child: ProductCard(
                  key: ValueKey(product.recordKey),
                  product: product,
                  categoryName: productCategoryLabel(
                    l10n,
                    product.category,
                  ),
                  onTap: () {
                    unawaited(
                      _openProduct(product.recordKey),
                    );
                  },
                ),
              );
            },
            childCount: state.products.length,
          ),
        ),
      ),

      const SliverToBoxAdapter(
        child: SizedBox(height: 24),
      ),
    ];
  }

  Widget _buildCount(
    BuildContext context,
    FavoritesState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toString();

    final count = NumberFormat.decimalPattern(
      locale,
    ).format(state.total);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        '${l10n.favoriteProductsCount}: $count',
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.favorite_border_rounded,
            size: 80,
            color: colors.onSurfaceVariant,
          ),

          const SizedBox(height: 16),

          Text(
            l10n.noFavoritesFound,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildMissingProducts(
    BuildContext context,
    FavoritesState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final isRemoving = state.missingKeys.any(
      state.isPending,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        16,
        0,
        16,
        12,
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                l10n.missingFavoriteProducts,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 8),

              TextButton.icon(
                onPressed: isRemoving
                    ? null
                    : _removeMissingProducts,
                icon: const Icon(Icons.delete_outline),
                label: Text(
                  l10n.removeMissingFavorites,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError(
    BuildContext context,
    ApiErrorType? type,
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
              _errorMessage(l10n, type),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 12),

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