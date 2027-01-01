import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/products_repository.dart';
import 'product_details_state.dart';

class ProductDetailsCubit extends Cubit<ProductDetailsState> {
  final ProductsRepository _repository;

  String? _recordKey;

  CancelToken? _detailsToken;
  CancelToken? _categoriesToken;

  ProductDetailsCubit(
    this._repository, {
    ProductModel? initialProduct,
  })  : _recordKey = initialProduct?.recordKey,
        super(
          ProductDetailsState(
            product: initialProduct,
            status: initialProduct == null
                ? ProductDetailsStatus.initial
                : ProductDetailsStatus.success,
          ),
        );

  // Load product details.
  Future<void> loadProduct(String recordKey) async {
    if (isClosed || state.isBusy) return;

    _recordKey = recordKey;

    _detailsToken?.cancel();

    final token = CancelToken();
    _detailsToken = token;

    emit(
      state.copyWith(
        status: ProductDetailsStatus.loading,
        action: ProductAction.none,
        actionStatus: ProductActionStatus.idle,
        clearProduct: true,
        clearError: true,
        clearActionError: true,
      ),
    );

    try {
      final product = await _repository.getProductByKey(
        recordKey,
        cancelToken: token,
      );

      if (!_isCurrentDetailsRequest(token)) return;

      emit(
        state.copyWith(
          status: ProductDetailsStatus.success,
          product: product,
          clearError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentDetailsRequest(token)) return;

      emit(
        state.copyWith(
          status: ProductDetailsStatus.failure,
          errorType: _mapError(error),
        ),
      );
    }
  }

  // Retry loading product details.
  Future<void> retry() async {
    final recordKey = _recordKey;

    if (recordKey != null) {
      await loadProduct(recordKey);
    }
  }

  // Load categories for the product form.
  Future<void> loadCategories() async {
    if (isClosed) return;

    _categoriesToken?.cancel();

    final token = CancelToken();
    _categoriesToken = token;

    emit(
      state.copyWith(
        categoriesStatus: ProductDetailsStatus.loading,
        clearCategoriesError: true,
      ),
    );

    try {
      final categories = await _repository.fetchCategories(
        cancelToken: token,
      );

      if (!_isCurrentCategoriesRequest(token)) return;

      emit(
        state.copyWith(
          categoriesStatus: ProductDetailsStatus.success,
          categories: categories,
          clearCategoriesError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentCategoriesRequest(token)) return;

      emit(
        state.copyWith(
          categoriesStatus: ProductDetailsStatus.failure,
          categoriesErrorType: _mapError(error),
        ),
      );
    }
  }

  // Add a new product.
  Future<bool> addProduct({
    required String title,
    required String description,
    required String category,
    required double price,
    required int stock,
    String thumbnail = '',
    List<String> images = const [],
  }) {
    return _runAction(
      ProductAction.add,
      () => _repository.addProduct(
        title: title,
        description: description,
        category: category,
        price: price,
        stock: stock,
        thumbnail: thumbnail,
        images: images,
      ),
    );
  }

  // Update an existing product.
  Future<bool> updateProduct(ProductModel product) {
    final currentProduct = state.product;

    if (currentProduct == null ||
        currentProduct.recordKey != product.recordKey) {
      return Future<bool>.value(false);
    }

    return _runAction(
      ProductAction.update,
      () => _repository.updateProduct(product),
    );
  }

  // Delete the current product.
  Future<bool> deleteProduct() {
    final product = state.product;

    if (product == null) {
      return Future<bool>.value(false);
    }

    return _runAction(
      ProductAction.delete,
      () async {
        await _repository.deleteProduct(product);

        return null;
      },
    );
  }

  // Execute add, update or delete operations.
  Future<bool> _runAction(
    ProductAction action,
    Future<ProductModel?> Function() operation,
  ) async {
    if (isClosed ||
        state.isBusy ||
        state.status == ProductDetailsStatus.loading) {
      return false;
    }

    _detailsToken?.cancel();
    _detailsToken = null;

    emit(
      state.copyWith(
        action: action,
        actionStatus: ProductActionStatus.running,
        clearActionError: true,
      ),
    );

    try {
      final product = await operation();

      if (isClosed) return true;

      final isDeleted = action == ProductAction.delete;

      _recordKey = isDeleted
          ? null
          : product?.recordKey ?? _recordKey;

      emit(
        state.copyWith(
          status: isDeleted
              ? ProductDetailsStatus.deleted
              : ProductDetailsStatus.success,
          product: product,
          clearProduct: isDeleted,
          actionStatus: ProductActionStatus.success,
          clearActionError: true,
          clearError: true,
        ),
      );

      return true;
    } catch (error) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          actionStatus: ProductActionStatus.failure,
          actionErrorType: _mapError(error),
        ),
      );

      return false;
    }
  }

  // Reset the last action status.
  void resetAction() {
    if (isClosed || state.isBusy) return;

    emit(
      state.copyWith(
        action: ProductAction.none,
        actionStatus: ProductActionStatus.idle,
        clearActionError: true,
      ),
    );
  }

  ApiErrorType _mapError(Object error) {
    if (error is ApiException) {
      return error.type;
    }

    return ApiErrorType.unknown;
  }

  bool _isCurrentDetailsRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_detailsToken, token);
  }

  bool _isCurrentCategoriesRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_categoriesToken, token);
  }

  @override
  Future<void> close() {
    _detailsToken?.cancel();
    _categoriesToken?.cancel();

    _detailsToken = null;
    _categoriesToken = null;

    return super.close();
  }
}