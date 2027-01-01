import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../products/data/models/product_model.dart';
import '../cubit/favorites_cubit.dart';
import '../cubit/favorites_state.dart';

class FavoriteButton extends StatelessWidget {
  final ProductModel product;
  final double iconSize;

  const FavoriteButton({
    super.key,
    required this.product,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;

    return BlocSelector<
        FavoritesCubit,
        FavoritesState,
        ({
          bool isFavorite,
          bool isPending,
          FavoritesStatus status,
        })>(
      selector: (state) {
        return (
          isFavorite: state.isFavorite(product.recordKey),
          isPending: state.isPending(product.recordKey),
          status: state.keysStatus,
        );
      },
      builder: (context, selection) {
        return IconButton(
          iconSize: iconSize,

          tooltip: selection.isFavorite
              ? l10n.removeFromFavorites
              : l10n.addToFavorites,

          onPressed: selection.isPending ||
                  selection.status == FavoritesStatus.loading
              ? null
              : () {
                  context
                      .read<FavoritesCubit>()
                      .toggleFavorite(product);
                },

          icon: selection.isPending
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : Icon(
                  selection.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: selection.isFavorite
                      ? colors.error
                      : colors.onSurfaceVariant,
                ),
        );
      },
    );
  }
}