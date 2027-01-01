import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';
import 'package:store/core/network/api_client.dart';
import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/l10n/app_localizations.dart';

import '../../data/dao/product_override_dao.dart';
import '../../data/datasources/products_remote_datasource.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/products_repository.dart';
import '../cubit/product_details_cubit.dart';
import '../cubit/product_details_state.dart';
import '../widgets/product_filter.dart';

class ProductFormScreen extends StatelessWidget {
  final ProductModel? product;

  const ProductFormScreen({
    super.key,
    this.product,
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

        final cubit = ProductDetailsCubit(
          repository,
          initialProduct: product,
        );

        unawaited(cubit.loadCategories());

        return cubit;
      },
      child: _ProductFormView(product: product),
    );
  }
}

class _ProductFormView extends StatefulWidget {
  final ProductModel? product;

  const _ProductFormView({
    this.product,
  });

  @override
  State<_ProductFormView> createState() =>
      _ProductFormViewState();
}

class _ProductFormViewState
    extends State<_ProductFormView> {

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;
  late final TextEditingController _thumbnailController;
  late final TextEditingController _imagesController;

  String? _selectedCategory;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();

    final product = widget.product;

    _titleController = TextEditingController(
      text: product?.title ?? '',
    );

    _descriptionController = TextEditingController(
      text: product?.description ?? '',
    );

    _priceController = TextEditingController(
      text: product?.price.toStringAsFixed(2) ?? '',
    );

    _stockController = TextEditingController(
      text: product?.stock.toString() ?? '',
    );

    _thumbnailController = TextEditingController(
      text: product?.thumbnail ?? '',
    );

    _imagesController = TextEditingController(
      text: product?.images.join('\n') ?? '',
    );

    _selectedCategory = product?.category;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _thumbnailController.dispose();
    _imagesController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<
        ProductDetailsCubit,
        ProductDetailsState>(
      builder: (context, state) {
        return PopScope<dynamic>(
          canPop: !state.isBusy,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                _isEditing
                    ? l10n.editProduct
                    : l10n.addProduct,
              ),
            ),
            body: SafeArea(
              top: false,
              child: Form(
                key: _formKey,
                autovalidateMode:
                    AutovalidateMode.onUserInteraction,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    _buildTitle(context, state),

                    const SizedBox(height: 16),

                    _buildCategory(context, state),

                    const SizedBox(height: 16),

                    _buildPrice(context, state),

                    const SizedBox(height: 16),

                    _buildStock(context, state),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _descriptionController,
                      enabled: !state.isBusy,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: l10n.productDescription,
                        prefixIcon:
                            const Icon(Icons.description_outlined),
                        border: const OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),

                    const SizedBox(height: 16),

                    _buildThumbnail(context, state),

                    const SizedBox(height: 16),

                    _buildImages(context, state),

                    const SizedBox(height: 24),

                    if (state.actionErrorType != null) ...[
                      Text(
                        _errorMessage(
                          l10n,
                          state.actionErrorType,
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color:
                              Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed:
                            state.isBusy ? null : _submit,
                        icon: state.isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          state.isSaving
                              ? l10n.productSaving
                              : l10n.save,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTitle(
    BuildContext context,
    ProductDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return TextFormField(
      controller: _titleController,
      enabled: !state.isBusy,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: l10n.productName,
        prefixIcon: const Icon(Icons.inventory_2_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return l10n.productNameRequired;
        }

        return null;
      },
    );
  }

  Widget _buildCategory(
    BuildContext context,
    ProductDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    final categoryNames = <String, String>{
      for (final category in state.categories)
        if (category.slug.isNotEmpty)
          category.slug: category.name,
    };

    final selected = _selectedCategory;

    if (selected != null && selected.isNotEmpty) {
      categoryNames.putIfAbsent(
        selected,
        () => selected.replaceAll('-', ' '),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: selected,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.productCategory,
            prefixIcon: const Icon(Icons.category_outlined),
            border: const OutlineInputBorder(),
          ),
          items: categoryNames.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(
                productCategoryLabel(
                  l10n,
                  entry.key,
                  fallback: entry.value,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: state.isBusy || categoryNames.isEmpty
              ? null
              : (value) {
                  setState(() {
                    _selectedCategory = value;
                  });
                },
          validator: (value) {
            if (value == null || value.isEmpty) {
              return l10n.productCategoryRequired;
            }

            return null;
          },
        ),

        if (state.categoriesStatus ==
            ProductDetailsStatus.loading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),

        if (state.categoriesStatus ==
            ProductDetailsStatus.failure) ...[
          const SizedBox(height: 8),

          Text(
            _errorMessage(l10n, state.categoriesErrorType),
          ),

          TextButton.icon(
            onPressed: state.isBusy
                ? null
                : context
                    .read<ProductDetailsCubit>()
                    .loadCategories,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.retry),
          ),
        ],
      ],
    );
  }

  Widget _buildPrice(
    BuildContext context,
    ProductDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return TextFormField(
      controller: _priceController,
      enabled: !state.isBusy,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
      ),
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: l10n.productPrice,
        prefixIcon: const Icon(Icons.payments_outlined),
        suffixText: 'USD',
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        if (_parsePrice(value ?? '') == null) {
          return l10n.productPriceInvalid;
        }

        return null;
      },
    );
  }

  Widget _buildStock(
    BuildContext context,
    ProductDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return TextFormField(
      controller: _stockController,
      enabled: !state.isBusy,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: l10n.productStock,
        prefixIcon: const Icon(Icons.warehouse_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        if (_parseStock(value ?? '') == null) {
          return l10n.productStockInvalid;
        }

        return null;
      },
    );
  }

  Widget _buildThumbnail(
    BuildContext context,
    ProductDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return TextFormField(
      controller: _thumbnailController,
      enabled: !state.isBusy,
      keyboardType: TextInputType.url,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: l10n.productThumbnailUrl,
        prefixIcon: const Icon(Icons.image_outlined),
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        final url = value?.trim() ?? '';

        if (url.isNotEmpty && !_isValidUrl(url)) {
          return l10n.productImageUrlInvalid;
        }

        return null;
      },
    );
  }

  Widget _buildImages(
    BuildContext context,
    ProductDetailsState state,
  ) {
    final l10n = AppLocalizations.of(context);

    return TextFormField(
      controller: _imagesController,
      enabled: !state.isBusy,
      maxLines: 4,
      keyboardType: TextInputType.multiline,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: l10n.productImagesUrls,
        helperText: l10n.productImagesHint,
        helperMaxLines: 2,
        prefixIcon: const Icon(Icons.photo_library_outlined),
        border: const OutlineInputBorder(),
        alignLabelWithHint: true,
      ),
      validator: (value) {
        final images = _parseImages(value ?? '');

        for (final image in images) {
          if (!_isValidUrl(image)) {
            return l10n.productImageUrlInvalid;
          }
        }

        return null;
      },
    );
  }

  Future<void> _submit() async {
    final cubit = context.read<ProductDetailsCubit>();

    if (cubit.state.isBusy) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final price = _parsePrice(_priceController.text);
    final stock = _parseStock(_stockController.text);
    final category = _selectedCategory;

    if (price == null ||
        stock == null ||
        category == null ||
        category.isEmpty) {
      return;
    }

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final thumbnail = _thumbnailController.text.trim();
    final images = _parseImages(_imagesController.text);

    final originalProduct = widget.product;

    bool saved;

    if (originalProduct != null) {
      saved = await cubit.updateProduct(
        originalProduct.copyWith(
          title: title,
          description: description,
          category: category,
          price: price,
          stock: stock,
          thumbnail: thumbnail,
          images: images,
        ),
      );
    } else {
      saved = await cubit.addProduct(
        title: title,
        description: description,
        category: category,
        price: price,
        stock: stock,
        thumbnail: thumbnail,
        images: images,
      );
    }

    if (!mounted) return;

  if (saved) {
  Navigator.pop<dynamic>(context, true);
}
  }

  String _normalizeDigits(String value) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';

    var result = value.trim();

    for (var i = 0; i < 10; i++) {
      result = result
          .replaceAll(arabic[i], '$i')
          .replaceAll(persian[i], '$i');
    }

    return result;
  }

  double? _parsePrice(String value) {
    final normalized = _normalizeDigits(value)
        .replaceAll('٫', '.')
        .replaceAll(',', '.');

    if (!RegExp(r'^\d+(\.\d{1,2})?$')
        .hasMatch(normalized)) {
      return null;
    }

    final price = double.tryParse(normalized);

    if (price == null ||
        !price.isFinite ||
        price < 0 ||
        price > 999999999.99) {
      return null;
    }

    return price;
  }

  int? _parseStock(String value) {
    final normalized = _normalizeDigits(value);

    if (!RegExp(r'^\d+$').hasMatch(normalized)) {
      return null;
    }

    final stock = int.tryParse(normalized);

    if (stock == null || stock < 0) {
      return null;
    }

    return stock;
  }

  List<String> _parseImages(String value) {
    return value
        .split(RegExp(r'\r?\n'))
        .map((image) => image.trim())
        .where((image) => image.isNotEmpty)
        .toSet()
        .toList();
  }

  bool _isValidUrl(String value) {
    final uri = Uri.tryParse(value);

    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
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