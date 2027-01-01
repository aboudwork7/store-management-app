import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../data/datasources/products_remote_datasource.dart';

class ProductSortSelector extends StatelessWidget {
  final ProductSort selectedSort;
  final ValueChanged<ProductSort> onChanged;
  final bool enabled;

  const ProductSortSelector({
    super.key,
    required this.selectedSort,
    required this.onChanged,
    this.enabled = true,
  });

  String _sortLabel(
    AppLocalizations l10n,
    ProductSort sort,
  ) {
    return switch (sort) {
      ProductSort.none => l10n.sortDefault,
      ProductSort.titleAsc => l10n.sortNameAsc,
      ProductSort.titleDesc => l10n.sortNameDesc,
      ProductSort.priceAsc => l10n.sortPriceAsc,
      ProductSort.priceDesc => l10n.sortPriceDesc,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return InputDecorator(
      decoration: InputDecoration(
        labelText: l10n.productSort,
        prefixIcon: const Icon(Icons.sort_rounded),
        border: const OutlineInputBorder(),
        enabled: enabled,
        isDense: true,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<ProductSort>(
          value: selectedSort,
          isExpanded: true,
          isDense: true,
          items: ProductSort.values.map((sort) {
            return DropdownMenuItem<ProductSort>(
              value: sort,
              child: Text(
                _sortLabel(l10n, sort),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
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