import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../data/models/category_model.dart';

String productCategoryLabel(
  AppLocalizations l10n,
  String slug, {
  String? fallback,
}) {
  return switch (slug) {
    'beauty' => l10n.categoryBeauty,
    'fragrances' => l10n.categoryFragrances,
    'furniture' => l10n.categoryFurniture,
    'groceries' => l10n.categoryGroceries,
    'home-decoration' => l10n.categoryHomeDecoration,
    'kitchen-accessories' => l10n.categoryKitchenAccessories,
    'laptops' => l10n.categoryLaptops,
    'mens-shirts' => l10n.categoryMensShirts,
    'mens-shoes' => l10n.categoryMensShoes,
    'mens-watches' => l10n.categoryMensWatches,
    'mobile-accessories' => l10n.categoryMobileAccessories,
    'motorcycle' => l10n.categoryMotorcycle,
    'skin-care' => l10n.categorySkinCare,
    'smartphones' => l10n.categorySmartphones,
    'sports-accessories' => l10n.categorySportsAccessories,
    'sunglasses' => l10n.categorySunglasses,
    'tablets' => l10n.categoryTablets,
    'tops' => l10n.categoryTops,
    'vehicle' => l10n.categoryVehicle,
    'womens-bags' => l10n.categoryWomensBags,
    'womens-dresses' => l10n.categoryWomensDresses,
    'womens-jewellery' => l10n.categoryWomensJewellery,
    'womens-shoes' => l10n.categoryWomensShoes,
    'womens-watches' => l10n.categoryWomensWatches,
    _ => fallback ?? slug.replaceAll('-', ' '),
  };
}

class ProductFilter extends StatelessWidget {
  final List<CategoryModel> categories;
  final String selectedCategory;
  final ValueChanged<String> onChanged;
  final bool enabled;

  const ProductFilter({
    super.key,
    required this.categories,
    required this.selectedCategory,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final categoryNames = <String, String>{
      for (final category in categories)
        if (category.slug.isNotEmpty)
          category.slug: category.name,
    };

    if (selectedCategory.isNotEmpty) {
      categoryNames.putIfAbsent(
        selectedCategory,
        () => selectedCategory.replaceAll('-', ' '),
      );
    }

    return InputDecorator(
      decoration: InputDecoration(
        labelText: l10n.productCategory,
        prefixIcon: const Icon(Icons.category_outlined),
        border: const OutlineInputBorder(),
        enabled: enabled,
        isDense: true,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedCategory,
          isExpanded: true,
          isDense: true,
          items: [
            DropdownMenuItem<String>(
              value: '',
              child: Text(
                l10n.allCategories,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            ...categoryNames.entries.map(
              (entry) => DropdownMenuItem<String>(
                value: entry.key,
                child: Text(
                  productCategoryLabel(
                    l10n,
                    entry.key,
                    fallback: entry.value,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: enabled
              ? (value) {
                  if (value != null) {
                    onChanged(value);
                  }
                }
              : null,
        ),
      ),
    );
  }
}