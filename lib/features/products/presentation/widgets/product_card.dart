import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:store/features/favorites/presentation/widgets/favorite_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/models/product_model.dart';

class ProductCard extends StatelessWidget {
  final ProductModel product;
  final String categoryName;
  final VoidCallback onTap;


  const ProductCard({
    super.key,
    required this.product,
    required this.categoryName,
    required this.onTap,
   
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    final locale = Localizations.localeOf(context).toString();

    final price = NumberFormat.simpleCurrency(
      locale: locale,
      name: 'USD',
    ).format(product.price);

    final rating = NumberFormat(
      '0.0',
      locale,
    ).format(product.rating);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildImage(context),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      categoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          price,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        if (product.rating > 0)
                          Tooltip(
                            message: l10n.productRating,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 19,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  rating,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    _buildStockBadge(context),
                  ],
                ),
              ),

              FavoriteButton(product: product),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final imageUrl = product.thumbnail.isNotEmpty
        ? product.thumbnail
        : product.images.isNotEmpty
            ? product.images.first
            : '';

    return Container(
      width: 96,
      height: 108,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageUrl.isEmpty
          ? _imagePlaceholder(context)
          : Image.network(
              imageUrl,
              fit: BoxFit.contain,
              cacheWidth: 240,
              errorBuilder: (context, error, stackTrace) {
                return _imagePlaceholder(context);
              },
            ),
    );
  }

  Widget _imagePlaceholder(BuildContext context) {
    return Center(
      child: Icon(
        Icons.inventory_2_outlined,
        size: 38,
        color: Theme.of(context)
            .colorScheme
            .onSurfaceVariant,
      ),
    );
  }

  Widget _buildStockBadge(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    final locale = Localizations.localeOf(context).toString();

    final stock = NumberFormat.decimalPattern(
      locale,
    ).format(product.stock);

    late final Color backgroundColor;
    late final Color textColor;
    late final String label;

    if (product.isOutOfStock) {
      backgroundColor = colors.errorContainer;
      textColor = colors.onErrorContainer;
      label = l10n.outOfStock;
    } else if (product.isLowStock) {
      backgroundColor = colors.tertiaryContainer;
      textColor = colors.onTertiaryContainer;
      label = '${l10n.productLowStock}: $stock';
    } else {
      backgroundColor = colors.secondaryContainer;
      textColor = colors.onSecondaryContainer;
      label = '${l10n.productStock}: $stock';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}