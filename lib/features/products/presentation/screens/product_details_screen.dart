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

import 'package:store/features/favorites/presentation/widgets/favorite_button.dart';
import 'package:store/features/favorites/presentation/cubit/favorites_cubit.dart';

import 'package:store/l10n/app_localizations.dart';

import '../../data/dao/product_override_dao.dart';
import '../../data/datasources/products_remote_datasource.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/products_repository.dart';

import '../cubit/product_details_cubit.dart';
import '../cubit/product_details_state.dart';

import '../widgets/product_filter.dart';
import '../widgets/product_image_slider.dart';

class ProductDetailsScreen extends StatelessWidget {
  final String recordKey;

  const ProductDetailsScreen({
    super.key,
    required this.recordKey,
  });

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

        final cubit = ProductDetailsCubit(repository);

        unawaited(cubit.loadProduct(recordKey));

        return cubit;
      },
      child: const _ProductDetailsView(),
    );
  }
}

class _ProductDetailsView extends StatelessWidget {
  const _ProductDetailsView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.productDetails),
      ),

      body: BlocBuilder<
          ProductDetailsCubit,
          ProductDetailsState>(
        builder: (context, state) {
          if (state.status ==
                  ProductDetailsStatus.initial ||
              state.status ==
                  ProductDetailsStatus.loading ||
              state.status ==
                  ProductDetailsStatus.deleted) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (state.status ==
              ProductDetailsStatus.failure) {
            return _buildError(
              context,
              state.errorType,
            );
          }

          final product = state.product;

          if (product == null) {
            return Center(
              child: Text(l10n.noData),
            );
          }

          return _buildProduct(
            context,
            state,
            product,
          );
        },
      ),
    );
  }

  // Product content.

  Widget _buildProduct(
    BuildContext context,
    ProductDetailsState state,
    ProductModel product,
  ) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    final l10n = AppLocalizations.of(context);

    final locale =
        Localizations.localeOf(context).toString();

    final price = NumberFormat.simpleCurrency(
      locale: locale,
      name: 'USD',
    ).format(product.price);

    final stock = NumberFormat.decimalPattern(
      locale,
    ).format(product.stock);

    final rating = NumberFormat(
      '0.0',
      locale,
    ).format(product.rating);

    return SafeArea(
      top: false,

      child: ListView(
        padding: const EdgeInsets.all(16),

        children: [
          // Product images.

          ProductImageSlider(
            images: product.images,
            thumbnail: product.thumbnail,
          ),

          const SizedBox(height: 24),

          // Product title and favorites.

          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Expanded(
                child: Text(
                  product.title,

                  style: theme.textTheme.headlineSmall
                      ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              FavoriteButton(
                product: product,
                iconSize: 28,
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Product category.

          Text(
            productCategoryLabel(
              l10n,
              product.category,
            ),

            style: theme.textTheme.bodyMedium
                ?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),

          const SizedBox(height: 16),

          // Product price.

          Text(
            price,

            style: theme.textTheme.headlineMedium
                ?.copyWith(
              fontWeight: FontWeight.bold,
              color: colors.primary,
            ),
          ),

          // Local product information.

          if (product.isLocal) ...[
            const SizedBox(height: 8),

            Text(
              l10n.productLocalOnly,

              style: theme.textTheme.bodySmall
                  ?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],

          const SizedBox(height: 20),

          // Stock and rating.

          Card(
            margin: EdgeInsets.zero,

            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.inventory_2_outlined,
                    color: colors.primary,
                  ),

                  title: Text(
                    l10n.productStock,
                  ),

                  subtitle: product.isOutOfStock
                      ? Text(l10n.outOfStock)
                      : product.isLowStock
                          ? Text(
                              l10n.productLowStock,
                            )
                          : null,

                  trailing: Text(
                    stock,

                    style: theme.textTheme.titleLarge
                        ?.copyWith(
                      fontWeight: FontWeight.bold,

                      color: product.isOutOfStock
                          ? colors.error
                          : colors.primary,
                    ),
                  ),
                ),

                if (product.rating > 0) ...[
                  const Divider(height: 1),

                  ListTile(
                    leading: const Icon(
                      Icons.star_rounded,
                      color: Colors.amber,
                    ),

                    title: Text(
                      l10n.productRating,
                    ),

                    trailing: Text(
                      '$rating / 5',

                      style:
                          theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Product description.

          Text(
            l10n.productDescription,

            style: theme.textTheme.titleLarge
                ?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            product.description.isEmpty
                ? l10n.noData
                : product.description,

            style: theme.textTheme.bodyLarge
                ?.copyWith(
              height: 1.6,
            ),
          ),

          const SizedBox(height: 24),

          // Action error.

          if (state.actionErrorType != null) ...[
            Text(
              _errorMessage(
                l10n,
                state.actionErrorType,
              ),

              style: theme.textTheme.bodyMedium
                  ?.copyWith(
                color: colors.error,
              ),
            ),

            const SizedBox(height: 12),
          ],

          // Edit product.

          FilledButton.icon(
            onPressed: state.isBusy
                ? null
                : () => _editProduct(
                      context,
                      product,
                    ),

            icon: const Icon(
              Icons.edit_outlined,
            ),

            label: Text(l10n.edit),
          ),

          const SizedBox(height: 12),

          // Delete product.

          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
            ),

            onPressed: state.isBusy
                ? null
                : () => _confirmDelete(
                      context,
                      product,
                    ),

            icon: state.isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,

                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(
                    Icons.delete_outline,
                  ),

            label: Text(l10n.delete),
          ),
        ],
      ),
    );
  }

  // Edit product.

  Future<void> _editProduct(
    BuildContext context,
    ProductModel product,
  ) async {
    final changed =
        await Navigator.pushNamed<dynamic>(
      context,
      AppRoutes.productForm,
      arguments: product,
    );

    if (!context.mounted) return;

    if (changed == true) {
      Navigator.pop<dynamic>(
        context,
        true,
      );
    }
  }

  // Confirm product deletion.

  Future<void> _confirmDelete(
    BuildContext context,
    ProductModel product,
  ) async {
    final l10n = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        final colors =
            Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          title: Text(l10n.delete),

          content: Text(
            '${l10n.confirmDeleteProduct}\n\n'
            '${product.title}',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child: Text(l10n.cancel),
            ),

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),

              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );

    if (!context.mounted ||
        confirmed != true) {
      return;
    }

    final deleted = await context
        .read<ProductDetailsCubit>()
        .deleteProduct();

    if (!context.mounted) return;

    if (deleted) {
      await context
          .read<FavoritesCubit>()
          .removeFavorite(product.recordKey);

      if (!context.mounted) return;

      Navigator.pop<dynamic>(
        context,
        true,
      );
    }
  }

  // Error widget.

  Widget _buildError(
    BuildContext context,
    ApiErrorType? type,
  ) {
    final l10n = AppLocalizations.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text(
              _errorMessage(l10n, type),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            FilledButton.icon(
              onPressed: context
                  .read<ProductDetailsCubit>()
                  .retry,

              icon: const Icon(
                Icons.refresh,
              ),

              label: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  // Localized error messages.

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
}