import 'package:equatable/equatable.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/datasources/products_remote_datasource.dart';
import '../../data/models/category_model.dart';
import '../../data/models/product_model.dart';

enum ProductsStatus {
  initial,
  loading,
  success,
  failure,
}

class ProductsState extends Equatable {
  final ProductsStatus status;
  final ProductsStatus categoriesStatus;

  final List<ProductModel> products;
  final List<CategoryModel> categories;

  final String query;
  final String category;
  final ProductSort sort;

  final int total;
  final int nextSkip;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isRefreshing;

  final ApiErrorType? errorType;
  final ApiErrorType? loadMoreErrorType;
  final ApiErrorType? categoriesErrorType;

  ProductsState({
    this.status = ProductsStatus.initial,
    this.categoriesStatus = ProductsStatus.initial,
    List<ProductModel> products = const [],
    List<CategoryModel> categories = const [],
    this.query = '',
    this.category = '',
    this.sort = ProductSort.none,
    this.total = 0,
    this.nextSkip = 0,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isRefreshing = false,
    this.errorType,
    this.loadMoreErrorType,
    this.categoriesErrorType,
  })  : products = List.unmodifiable(products),
        categories = List.unmodifiable(categories);

  ProductsState copyWith({
    ProductsStatus? status,
    ProductsStatus? categoriesStatus,
    List<ProductModel>? products,
    List<CategoryModel>? categories,
    String? query,
    String? category,
    ProductSort? sort,
    int? total,
    int? nextSkip,
    bool? hasMore,
    bool? isLoadingMore,
    bool? isRefreshing,
    ApiErrorType? errorType,
    ApiErrorType? loadMoreErrorType,
    ApiErrorType? categoriesErrorType,
    bool clearError = false,
    bool clearLoadMoreError = false,
    bool clearCategoriesError = false,
  }) {
    return ProductsState(
      status: status ?? this.status,
      categoriesStatus:
          categoriesStatus ?? this.categoriesStatus,
      products: products ?? this.products,
      categories: categories ?? this.categories,
      query: query ?? this.query,
      category: category ?? this.category,
      sort: sort ?? this.sort,
      total: total ?? this.total,
      nextSkip: nextSkip ?? this.nextSkip,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore:
          isLoadingMore ?? this.isLoadingMore,
      isRefreshing:
          isRefreshing ?? this.isRefreshing,
      errorType: clearError
          ? null
          : errorType ?? this.errorType,
      loadMoreErrorType: clearLoadMoreError
          ? null
          : loadMoreErrorType ?? this.loadMoreErrorType,
      categoriesErrorType: clearCategoriesError
          ? null
          : categoriesErrorType ??
              this.categoriesErrorType,
    );
  }

  @override
  List<Object?> get props => [
        status,
        categoriesStatus,
        products,
        categories,
        query,
        category,
        sort,
        total,
        nextSkip,
        hasMore,
        isLoadingMore,
        isRefreshing,
        errorType,
        loadMoreErrorType,
        categoriesErrorType,
      ];
}