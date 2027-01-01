import 'dart:math';

import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../products/data/models/product_model.dart';
import '../../../products/data/repositories/products_repository.dart';
import '../dao/favorites_dao.dart';

class FavoriteProductsResult {
  final List<ProductModel> products;
  final Set<String> missingKeys;
  final Set<String> failedKeys;
  final ApiErrorType? errorType;

  FavoriteProductsResult({
    required List<ProductModel> products,
    Set<String> missingKeys = const {},
    Set<String> failedKeys = const {},
    this.errorType,
  })  : products = List.unmodifiable(products),
        missingKeys = Set.unmodifiable(missingKeys),
        failedKeys = Set.unmodifiable(failedKeys);

  bool get hasPartialError => failedKeys.isNotEmpty;
}

class FavoritesRepository {
  final FavoritesDao _favoritesDao;
  final ProductsRepository _productsRepository;

  FavoritesRepository(
    this._favoritesDao,
    this._productsRepository,
  );

  int get accountId => _productsRepository.accountId;

  static const int _batchSize = 4;

  // Get saved favorite product keys.
  Future<List<String>> getFavoriteKeys() async {
    final entries = await _favoritesDao.getAll(
      accountId: accountId,
    );

    return entries
        .map((entry) => entry.productKey)
        .toList();
  }

  // Check favorite status.
  Future<bool> isFavorite(String productKey) {
    return _favoritesDao.isFavorite(
      accountId: accountId,
      productKey: productKey,
    );
  }

  // Add a product to favorites.
  Future<void> addFavorite(String productKey) {
    return _favoritesDao.addFavorite(
      accountId: accountId,
      productKey: productKey,
    );
  }

  // Remove a product from favorites.
  Future<void> removeFavorite(String productKey) {
    return _favoritesDao.removeFavorite(
      accountId: accountId,
      productKey: productKey,
    );
  }

  // Toggle favorite status.
  Future<bool> toggleFavorite(String productKey) {
    return _favoritesDao.toggleFavorite(
      accountId: accountId,
      productKey: productKey,
    );
  }

  // Load favorite products in small batches.
  Future<FavoriteProductsResult> fetchFavoriteProducts({
    required Iterable<String> productKeys,
    CancelToken? cancelToken,
  }) async {
    final keys = productKeys.toSet().toList();

    final products = <ProductModel>[];
    final missingKeys = <String>{};
    final failedKeys = <String>{};

    ApiErrorType? firstError;

    for (int i = 0; i < keys.length; i += _batchSize) {
      _checkCancelled(cancelToken);

      final batch = keys.sublist(
        i,
        min(i + _batchSize, keys.length),
      );

      final results = await Future.wait(
        batch.map((key) {
          return _loadProduct(
            key,
            cancelToken,
          );
        }),
      );

      _checkCancelled(cancelToken);

      for (final result in results) {
        final product = result.product;

        if (product != null) {
          products.add(product);
        } else if (
            result.errorType == ApiErrorType.notFound) {
          missingKeys.add(result.productKey);
        } else {
          failedKeys.add(result.productKey);

          firstError ??=
              result.errorType ?? ApiErrorType.unknown;
        }
      }
    }

    return FavoriteProductsResult(
      products: products,
      missingKeys: missingKeys,
      failedKeys: failedKeys,
      errorType: firstError,
    );
  }

  // Get one product from local storage or API.
  Future<_FavoriteLookup> _loadProduct(
    String productKey,
    CancelToken? cancelToken,
  ) async {
    try {
      _checkCancelled(cancelToken);

      final product =
          await _productsRepository.getProductByKey(
        productKey,
        cancelToken: cancelToken,
      );

      _checkCancelled(cancelToken);

      return _FavoriteLookup(
        productKey: productKey,
        product: product,
      );
    } on ApiException catch (error) {
      if (error.type == ApiErrorType.cancelled) {
        rethrow;
      }

      return _FavoriteLookup(
        productKey: productKey,
        errorType: error.type,
      );
    } catch (_) {
      _checkCancelled(cancelToken);

      return _FavoriteLookup(
        productKey: productKey,
        errorType: ApiErrorType.unknown,
      );
    }
  }

  void _checkCancelled(CancelToken? cancelToken) {
    if (cancelToken?.isCancelled ?? false) {
      throw const ApiException(
        type: ApiErrorType.cancelled,
      );
    }
  }
}

class _FavoriteLookup {
  final String productKey;
  final ProductModel? product;
  final ApiErrorType? errorType;

  const _FavoriteLookup({
    required this.productKey,
    this.product,
    this.errorType,
  });
}