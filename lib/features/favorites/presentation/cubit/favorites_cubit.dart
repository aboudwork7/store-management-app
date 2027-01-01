import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../products/data/models/product_model.dart';
import '../../data/repositories/favorites_repository.dart';
import 'favorites_state.dart';

class FavoritesCubit extends Cubit<FavoritesState> {
  final FavoritesRepository _repository;

  Future<void>? _keysLoadFuture;
  CancelToken? _productsToken;

  FavoritesCubit(this._repository)
      : super(FavoritesState());

  Future<void> initialize() {
    return loadFavoriteKeys();
  }

  // Load saved favorite keys.
  Future<void> loadFavoriteKeys() async {
    if (isClosed) return;

    final current = _keysLoadFuture;

    if (current != null) {
      await current;
      return;
    }

    if (state.keysStatus == FavoritesStatus.success) {
      return;
    }

    final future = _loadKeys();

    _keysLoadFuture = future;

    try {
      await future;
    } finally {
      if (identical(_keysLoadFuture, future)) {
        _keysLoadFuture = null;
      }
    }
  }

  Future<void> _loadKeys() async {
    emit(
      state.copyWith(
        keysStatus: FavoritesStatus.loading,
        clearKeysError: true,
      ),
    );

    try {
      final keys = await _repository.getFavoriteKeys();

      if (isClosed) return;

      emit(
        state.copyWith(
          keysStatus: FavoritesStatus.success,
          favoriteKeys: keys.toSet(),
          clearKeysError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;

      emit(
        state.copyWith(
          keysStatus: FavoritesStatus.failure,
          keysErrorType: _mapError(error),
        ),
      );
    }
  }

  // Load details of favorite products.
  Future<void> loadFavorites() async {
    await loadFavoriteKeys();

    if (isClosed ||
        state.keysStatus != FavoritesStatus.success) {
      return;
    }

    _productsToken?.cancel();

    final token = CancelToken();
    _productsToken = token;

    final requestedKeys = state.favoriteKeys.toSet();

    emit(
      state.copyWith(
        productsStatus: FavoritesStatus.loading,
        clearProductsError: true,
      ),
    );

    try {
      final result =
          await _repository.fetchFavoriteProducts(
        productKeys: requestedKeys,
        cancelToken: token,
      );

      if (!_isCurrentRequest(token)) return;

      final currentKeys = state.favoriteKeys;

      final merged = <String, ProductModel>{
        for (final product in state.products)
          if (!requestedKeys.contains(product.recordKey))
            product.recordKey: product,

        for (final product in result.products)
          if (currentKeys.contains(product.recordKey))
            product.recordKey: product,
      };

      final orderedProducts = <ProductModel>[
        for (final key in currentKeys)
          if (merged.containsKey(key)) merged[key]!,
      ];

      final missingKeys = result.missingKeys
          .intersection(currentKeys);

      final failedKeys = result.failedKeys
          .intersection(currentKeys);

      emit(
        state.copyWith(
          productsStatus:
              orderedProducts.isEmpty &&
                      failedKeys.isNotEmpty
                  ? FavoritesStatus.failure
                  : FavoritesStatus.success,
          products: orderedProducts,
          missingKeys: missingKeys,
          failedKeys: failedKeys,
          productsErrorType: result.errorType,
          clearProductsError: failedKeys.isEmpty,
        ),
      );
    } catch (error) {
      if (!_isCurrentRequest(token)) return;

      emit(
        state.copyWith(
          productsStatus: FavoritesStatus.failure,
          productsErrorType: _mapError(error),
        ),
      );
    }
  }

  // Add or remove a favorite.
  Future<void> toggleFavorite(
    ProductModel product,
  ) async {
    await loadFavoriteKeys();

    if (isClosed ||
        state.keysStatus != FavoritesStatus.success ||
        state.isPending(product.recordKey)) {
      return;
    }

    await _changeFavorite(
      product.recordKey,
      product: product,
      operation: () {
        return _repository.toggleFavorite(
          product.recordKey,
        );
      },
    );
  }

  // Remove a favorite by its key.
  Future<void> removeFavorite(
    String productKey,
  ) async {
    await loadFavoriteKeys();

    if (isClosed ||
        state.keysStatus != FavoritesStatus.success ||
        state.isPending(productKey)) {
      return;
    }

    await _changeFavorite(
      productKey,
      operation: () async {
        await _repository.removeFavorite(productKey);

        return false;
      },
    );
  }

  // Execute a favorite mutation.
  Future<void> _changeFavorite(
    String productKey, {
    ProductModel? product,
    required Future<bool> Function() operation,
  }) async {
    emit(
      state.copyWith(
        pendingKeys: {
          ...state.pendingKeys,
          productKey,
        },
        clearMutationError: true,
      ),
    );

    try {
      final isFavorite = await operation();

      if (isClosed) return;

      final keys = <String>{
        if (isFavorite) productKey,

        ...state.favoriteKeys.where(
          (key) => key != productKey,
        ),
      };

      final products = <ProductModel>[
        if (isFavorite && product != null)
          product,

        ...state.products.where(
          (item) => item.recordKey != productKey,
        ),
      ];

      final pendingKeys = {
        ...state.pendingKeys,
      }..remove(productKey);

      final missingKeys = {
        ...state.missingKeys,
      }..remove(productKey);

      final failedKeys = {
        ...state.failedKeys,
      }..remove(productKey);

      emit(
        state.copyWith(
          favoriteKeys: keys,
          products: products,
          pendingKeys: pendingKeys,
          missingKeys: missingKeys,
          failedKeys: failedKeys,
          clearProductsError: failedKeys.isEmpty,
          clearMutationError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;

      final pendingKeys = {
        ...state.pendingKeys,
      }..remove(productKey);

      emit(
        state.copyWith(
          pendingKeys: pendingKeys,
          mutationErrorType: _mapError(error),
          mutationErrorKey: productKey,
        ),
      );
    }
  }

  // Clear mutation error after displaying it.
  void clearMutationError() {
    if (isClosed) return;

    emit(
      state.copyWith(
        clearMutationError: true,
      ),
    );
  }

  ApiErrorType _mapError(Object error) {
    if (error is ApiException) {
      return error.type;
    }

    return ApiErrorType.unknown;
  }

  bool _isCurrentRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_productsToken, token);
  }

  @override
  Future<void> close() {
    _productsToken?.cancel();
    _productsToken = null;

    return super.close();
  }
}