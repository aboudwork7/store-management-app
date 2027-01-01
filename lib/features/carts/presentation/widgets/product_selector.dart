import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:store/l10n/app_localizations.dart';
import 'package:store/features/products/data/models/product_model.dart';

import '../../data/repositories/carts_repository.dart';
import '../cubit/cart_editor_cubit.dart';
import '../cubit/cart_editor_state.dart';

import 'customer_selector.dart';

class ProductSelector extends StatelessWidget {
  final CartsRepository repository;

  const ProductSelector({
    super.key,
    required this.repository,
  });

  Future<void> _selectProduct(
    BuildContext context,
  ) async {
    final l10n = AppLocalizations.of(context);
    final editor = context.read<CartEditorCubit>();

    final currency = NumberFormat.simpleCurrency(
      name: 'USD',
      locale: l10n.localeName,
    );

    final product = await showCartPicker<ProductModel>(
      context: context,
      title: l10n.cartSelectProduct,
      emptyMessage: l10n.noProductsFound,
      loadMoreLabel: l10n.loadMoreProducts,

      keyOf: (product) => product.recordKey,

      loader: (query, skip, token) async {
        final page = await repository.fetchProducts(
          query: query,
          skip: skip,
          limit: 20,
          cancelToken: token,
        );

        return (
          items: page.products,
          nextSkip: page.nextSkip,
          hasMore: page.hasMore,
        );
      },

      itemBuilder: (context, product, select) {
        final inStock = product.stock > 0;
        final colors = Theme.of(context).colorScheme;

        return ListTile(
          enabled: inStock,

          leading: SizedBox(
            width: 54,
            height: 54,

            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),

              child: product.thumbnail.isEmpty
                  ? const Icon(
                      Icons.inventory_2_outlined,
                    )
                  : Image.network(
                      product.thumbnail,
                      fit: BoxFit.cover,

                      errorBuilder: (_, _, _) {
                        return const Icon(
                          Icons.inventory_2_outlined,
                        );
                      },
                    ),
            ),
          ),

          title: Text(
            product.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),

          subtitle: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Text(
                currency.format(product.price),
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),

              Text(
                inStock
                    ? '${l10n.productStock}: '
                        '${product.stock}'
                    : l10n.outOfStock,

                style: TextStyle(
                  color: inStock
                      ? colors.onSurfaceVariant
                      : colors.error,
                ),
              ),
            ],
          ),

          trailing: inStock
              ? Icon(
                  Icons.add_circle_outline,
                  color: colors.primary,
                )
              : null,

          onTap: inStock ? select : null,
        );
      },
    );

    if (!context.mounted || editor.isClosed) return;

    if (product != null) {
      editor.addProduct(product);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<CartEditorCubit, CartEditorState>(
      builder: (context, state) {
        return SizedBox(
          width: double.infinity,

          child: OutlinedButton.icon(
            onPressed: state.canEdit
                ? () => _selectProduct(context)
                : null,

            icon: const Icon(
              Icons.add_shopping_cart,
            ),

            label: Text(
              l10n.cartSelectProduct,
            ),

            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 52),
            ),
          ),
        );
      },
    );
  }
}