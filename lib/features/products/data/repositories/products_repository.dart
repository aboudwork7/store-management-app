import 'dart:math';

import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../dao/product_override_dao.dart';
import '../datasources/products_remote_datasource.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

class ProductsRepository {
  final ProductsRemoteDataSource _remoteDataSource;
  final ProductOverrideDao _overrideDao;
  final int accountId;

  _ProductsSnapshot? _snapshot;
  int _revision = 0;

  ProductsRepository(
    this._remoteDataSource,
    this._overrideDao, {
    required this.accountId,
  });

  // Get products with local overrides.
  Future<ProductsPage> fetchProducts({
    int limit = 20,
    int skip = 0,
    String query = '',
    String? category,
    ProductSort sort = ProductSort.none,
    CancelToken? cancelToken,
  }) async {
    if (limit < 0 || skip < 0) {
      throw ArgumentError('Invalid pagination values');
    }

    _checkCancelled(cancelToken);

    final searchQuery = query.trim();
    final selectedCategory = category?.trim() ?? '';

    if (skip == 0) {
      _snapshot = null;
    }

    final cached = _snapshot;

    if (skip > 0 &&
        cached != null &&
        cached.query == searchQuery &&
        cached.category == selectedCategory &&
        cached.sort == sort) {
      return _paginate(
        cached.products,
        skip: skip,
        limit: limit,
      );
    }

    final revision = _revision;

    final overrides = await _overrideDao.getAll(
      accountId: accountId,
    );

    _checkCancelled(cancelToken);

    final hasCombinedFilters =
        searchQuery.isNotEmpty &&
        selectedCategory.isNotEmpty;

    // Use direct API pagination when possible.
    if (overrides.isEmpty && !hasCombinedFilters) {
      return _remoteDataSource.fetchProducts(
        limit: limit,
        skip: skip,
        query: searchQuery,
        category: selectedCategory,
        sort: sort,
        cancelToken: cancelToken,
      );
    }

    // Collect remote products for an accurate merge.
    final remoteProducts = <ProductModel>[];

    int remoteSkip = 0;

    while (true) {
      _checkCancelled(cancelToken);

      final page = await _remoteDataSource.fetchProducts(
        limit: 50,
        skip: remoteSkip,
        query: searchQuery,
        category: searchQuery.isEmpty
            ? selectedCategory
            : null,
        cancelToken: cancelToken,
      );

      remoteProducts.addAll(page.products);

      if (!page.hasMore ||
          page.nextSkip <= remoteSkip) {
        break;
      }

      remoteSkip = page.nextSkip;
    }

    _checkCancelled(cancelToken);

    final overriddenKeys = overrides
        .map((item) => item.recordKey)
        .toSet();

    final merged = <String, ProductModel>{};

    // Keep remote products without local overrides.
    for (final product in remoteProducts) {
      if (overriddenKeys.contains(product.recordKey)) {
        continue;
      }

      if (selectedCategory.isNotEmpty &&
          product.category != selectedCategory) {
        continue;
      }

      merged[product.recordKey] = product;
    }

    // Add local products and edited products.
    for (final item in overrides) {
      final product = item.product;

      if (product == null) {
        continue;
      }

      if (!_matchesFilters(
        product,
        query: searchQuery,
        category: selectedCategory,
      )) {
        continue;
      }

      merged[product.recordKey] = product;
    }

    final products = merged.values.toList();

    _sortProducts(products, sort);

    _checkCancelled(cancelToken);

    if (revision == _revision) {
      _snapshot = _ProductsSnapshot(
        query: searchQuery,
        category: selectedCategory,
        sort: sort,
        products: products,
      );
    }

    return _paginate(
      products,
      skip: skip,
      limit: limit,
    );
  }

  // Get product details from local storage or API.
  Future<ProductModel> getProductByKey(
    String recordKey, {
    CancelToken? cancelToken,
  }) async {
    final override = await _overrideDao.getOverride(
      accountId: accountId,
      recordKey: recordKey,
    );

    _checkCancelled(cancelToken);

    if (override != null) {
      final product = override.product;

      if (product == null) {
        throw const ApiException(
          type: ApiErrorType.notFound,
        );
      }

      return product;
    }

    if (!recordKey.startsWith('remote:')) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    final id = int.tryParse(
      recordKey.substring('remote:'.length),
    );

    if (id == null || id <= 0) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    return _remoteDataSource.fetchProductById(
      id,
      cancelToken: cancelToken,
    );
  }

  // Get product categories.
  Future<List<CategoryModel>> fetchCategories({
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchCategories(
      cancelToken: cancelToken,
    );
  }

  // Add a new product.
  Future<ProductModel> addProduct({
    required String title,
    required String description,
    required String category,
    required double price,
    required int stock,
    String thumbnail = '',
    List<String> images = const [],
  }) async {
    final product = ProductModel(
      recordKey: _generateLocalKey(),
      title: title.trim(),
      description: description.trim(),
      category: category.trim(),
      price: price,
      stock: stock,
      thumbnail: thumbnail.trim(),
      images: images,
    );

    _validateProduct(product);

    await _remoteDataSource.addProduct(product);

    await _overrideDao.saveProduct(
      accountId: accountId,
      product: product,
    );

    _invalidateSnapshot();

    return product;
  }

  // Update an existing product.
  Future<ProductModel> updateProduct(
    ProductModel product,
  ) async {
    _validateProduct(product);

    if (!product.isLocal) {
      await _remoteDataSource.updateProduct(product);
    }

    await _overrideDao.saveProduct(
      accountId: accountId,
      product: product,
    );

    _invalidateSnapshot();

    return product;
  }

  // Delete a product.
  Future<void> deleteProduct(
    ProductModel product,
  ) async {
    final remoteId = product.remoteId;

    if (remoteId != null) {
      await _remoteDataSource.deleteProduct(remoteId);
    }

    await _overrideDao.markDeleted(
      accountId: accountId,
      recordKey: product.recordKey,
      remoteId: remoteId,
    );

    _invalidateSnapshot();
  }

  // Filter local products.
  bool _matchesFilters(
    ProductModel product, {
    required String query,
    required String category,
  }) {
    if (category.isNotEmpty &&
        product.category != category) {
      return false;
    }

    if (query.isEmpty) {
      return true;
    }

    final normalizedQuery = query.toLowerCase();

    return product.title
            .toLowerCase()
            .contains(normalizedQuery) ||
        product.description
            .toLowerCase()
            .contains(normalizedQuery) ||
        product.category
            .toLowerCase()
            .contains(normalizedQuery);
  }

  // Sort merged products.
  void _sortProducts(
    List<ProductModel> products,
    ProductSort sort,
  ) {
    products.sort((a, b) {
      int result;

      switch (sort) {
        case ProductSort.none:
          result = 0;
          break;

        case ProductSort.titleAsc:
          result = a.title
              .toLowerCase()
              .compareTo(b.title.toLowerCase());
          break;

        case ProductSort.titleDesc:
          result = b.title
              .toLowerCase()
              .compareTo(a.title.toLowerCase());
          break;

        case ProductSort.priceAsc:
          result = a.price.compareTo(b.price);
          break;

        case ProductSort.priceDesc:
          result = b.price.compareTo(a.price);
          break;
      }

      if (result != 0) {
        return result;
      }

      final aId = a.remoteId;
      final bId = b.remoteId;

      if (aId != null && bId != null) {
        return aId.compareTo(bId);
      }

      if (aId != null) {
        return -1;
      }

      if (bId != null) {
        return 1;
      }

      return a.recordKey.compareTo(b.recordKey);
    });
  }

  // Apply pagination to merged products.
  ProductsPage _paginate(
    List<ProductModel> products, {
    required int skip,
    required int limit,
  }) {
    final start = min(skip, products.length);

    final end = limit == 0
        ? products.length
        : min(start + limit, products.length);

    return ProductsPage(
      products: products.sublist(start, end),
      total: products.length,
      skip: skip,
      limit: limit,
    );
  }

  // Validate product data before saving.
  void _validateProduct(ProductModel product) {
    if (product.title.trim().isEmpty ||
        product.category.trim().isEmpty ||
        !product.price.isFinite ||
        product.price < 0 ||
        product.stock < 0) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }
  }

  // Generate a unique local product key.
  String _generateLocalKey() {
    final random = Random.secure();

    final id = List.generate(
      16,
      (_) => random.nextInt(256)
          .toRadixString(16)
          .padLeft(2, '0'),
    ).join();

    return 'local:$id';
  }

  // Check whether the request was cancelled.
  void _checkCancelled(CancelToken? cancelToken) {
    if (cancelToken?.isCancelled ?? false) {
      throw const ApiException(
        type: ApiErrorType.cancelled,
      );
    }
  }

  // Clear cached results after local changes.
  void _invalidateSnapshot() {
    _snapshot = null;
    _revision++;
  }
}

class _ProductsSnapshot {
  final String query;
  final String category;
  final ProductSort sort;
  final List<ProductModel> products;

  _ProductsSnapshot({
    required this.query,
    required this.category,
    required this.sort,
    required List<ProductModel> products,
  }) : products = List.unmodifiable(products);
}