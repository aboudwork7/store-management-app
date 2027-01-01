import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/datasources/products_remote_datasource.dart';
import '../../data/models/product_model.dart';
import '../../data/repositories/products_repository.dart';
import 'products_state.dart';

class ProductsCubit extends Cubit<ProductsState> {
  final ProductsRepository _repository;

  static const int _pageSize = 20;

  Timer? _searchDebounce;

  CancelToken? _productsToken;
  CancelToken? _categoriesToken;

  ProductsCubit(this._repository)
      : super(ProductsState());

  // Load products and categories concurrently.
  Future<void> initialize() async {
    await Future.wait<void>([
      loadProducts(),
      loadCategories(),
    ]);
  }

  // Load the first products page.
  Future<void> loadProducts() {
    return _loadFirstPage();
  }

  // Refresh the current products list.
  Future<void> refresh() {
    return _loadFirstPage(
      keepProducts: state.status == ProductsStatus.success,
    );
  }

  // Load product categories.
  Future<void> loadCategories() async {
    if (isClosed) return;

    _categoriesToken?.cancel();

    final token = CancelToken();
    _categoriesToken = token;

    emit(
      state.copyWith(
        categoriesStatus: ProductsStatus.loading,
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
          categoriesStatus: ProductsStatus.success,
          categories: categories,
          clearCategoriesError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentCategoriesRequest(token)) return;

      emit(
        state.copyWith(
          categoriesStatus: ProductsStatus.failure,
          categoriesErrorType: _mapError(error),
        ),
      );
    }
  }

  // Handle search input with debounce.
  void onSearchChanged(String value) {
    if (isClosed) return;

    final query = value.trim();

    if (query == state.query) return;

    _cancelSearchDebounce();
    _cancelProductsRequest();

    emit(
      _resetProductsState(query: query),
    );

    _searchDebounce = Timer(
      const Duration(milliseconds: 400),
      () {
        _searchDebounce = null;

        if (!isClosed) {
          unawaited(loadProducts());
        }
      },
    );
  }

  // Filter by category.
  Future<void> setCategory(String? category) {
    if (isClosed) return Future<void>.value();

    final selectedCategory = category?.trim() ?? '';

    if (selectedCategory == state.category) {
      return Future<void>.value();
    }

    return _loadFirstPage(
      category: selectedCategory,
    );
  }

  // Sort products.
  Future<void> setSort(ProductSort sort) {
    if (isClosed || sort == state.sort) {
      return Future<void>.value();
    }

    return _loadFirstPage(sort: sort);
  }

  // Reset search, category and sorting.
  Future<void> clearFilters() {
    return _loadFirstPage(
      query: '',
      category: '',
      sort: ProductSort.none,
    );
  }

  // Load first page with current filters.
  Future<void> _loadFirstPage({
    String? query,
    String? category,
    ProductSort? sort,
    bool keepProducts = false,
  }) async {
    if (isClosed) return;

    _cancelSearchDebounce();
    _cancelProductsRequest();

    final token = CancelToken();
    _productsToken = token;

    if (keepProducts) {
      emit(
        state.copyWith(
          isRefreshing: true,
          isLoadingMore: false,
          clearError: true,
          clearLoadMoreError: true,
        ),
      );
    } else {
      emit(
        _resetProductsState(
          query: query,
          category: category,
          sort: sort,
        ),
      );
    }

    try {
      final page = await _repository.fetchProducts(
        limit: _pageSize,
        skip: 0,
        query: state.query,
        category: state.category,
        sort: state.sort,
        cancelToken: token,
      );

      if (!_isCurrentProductsRequest(token)) return;

      emit(
        state.copyWith(
          status: ProductsStatus.success,
          products: page.products,
          total: page.total,
          nextSkip: page.nextSkip,
          hasMore: page.hasMore,
          isRefreshing: false,
          isLoadingMore: false,
          clearError: true,
          clearLoadMoreError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentProductsRequest(token)) return;

      emit(
        state.copyWith(
          status: keepProducts
              ? ProductsStatus.success
              : ProductsStatus.failure,
          isRefreshing: false,
          isLoadingMore: false,
          errorType: _mapError(error),
        ),
      );
    }
  }

  // Load the next products page.
  Future<void> loadMore() async {
    if (isClosed ||
        state.status != ProductsStatus.success ||
        state.isLoadingMore ||
        state.isRefreshing ||
        !state.hasMore ||
        _searchDebounce != null) {
      return;
    }

    _cancelProductsRequest();

    final token = CancelToken();
    _productsToken = token;

    final offset = state.nextSkip;

    emit(
      state.copyWith(
        isLoadingMore: true,
        clearLoadMoreError: true,
      ),
    );

    try {
      final page = await _repository.fetchProducts(
        limit: _pageSize,
        skip: offset,
        query: state.query,
        category: state.category,
        sort: state.sort,
        cancelToken: token,
      );

      if (!_isCurrentProductsRequest(token)) return;

      // Prevent duplicated products.
      final merged = <String, ProductModel>{
        for (final product in state.products)
          product.recordKey: product,
        for (final product in page.products)
          product.recordKey: product,
      };

      emit(
        state.copyWith(
          products: merged.values.toList(),
          total: page.total,
          nextSkip: page.nextSkip,
          hasMore:
              page.hasMore && page.nextSkip > offset,
          isLoadingMore: false,
          clearLoadMoreError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentProductsRequest(token)) return;

      emit(
        state.copyWith(
          isLoadingMore: false,
          loadMoreErrorType: _mapError(error),
        ),
      );
    }
  }

  ProductsState _resetProductsState({
    String? query,
    String? category,
    ProductSort? sort,
  }) {
    return state.copyWith(
      status: ProductsStatus.loading,
      products: const [],
      query: query,
      category: category,
      sort: sort,
      total: 0,
      nextSkip: 0,
      hasMore: false,
      isRefreshing: false,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );
  }

  ApiErrorType _mapError(Object error) {
    if (error is ApiException) {
      return error.type;
    }

    return ApiErrorType.unknown;
  }

  bool _isCurrentProductsRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_productsToken, token);
  }

  bool _isCurrentCategoriesRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_categoriesToken, token);
  }

  void _cancelProductsRequest() {
    _productsToken?.cancel();
    _productsToken = null;
  }

  void _cancelSearchDebounce() {
    _searchDebounce?.cancel();
    _searchDebounce = null;
  }

  @override
  Future<void> close() {
    _cancelSearchDebounce();
    _cancelProductsRequest();
    _categoriesToken?.cancel();
    _categoriesToken = null;

    return super.close();
  }
}