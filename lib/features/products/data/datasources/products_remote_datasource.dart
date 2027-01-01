import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_error_handler.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';

enum ProductSort {
  none(null, null),
  titleAsc('title', 'asc'),
  titleDesc('title', 'desc'),
  priceAsc('price', 'asc'),
  priceDesc('price', 'desc');

  const ProductSort(this.sortBy, this.order);

  final String? sortBy;
  final String? order;
}

class ProductsPage {
  final List<ProductModel> products;
  final int total;
  final int skip;
  final int limit;

  ProductsPage({
    required List<ProductModel> products,
    required this.total,
    required this.skip,
    required this.limit,
  }) : products = List.unmodifiable(products);

  int get nextSkip => skip + products.length;

  bool get hasMore =>
      products.isNotEmpty && nextSkip < total;

  factory ProductsPage.fromJson(
    Map<String, dynamic> json,
  ) {
    final items = json['products'];
    final total = json['total'];
    final skip = json['skip'];
    final limit = json['limit'];

    if (items is! List ||
        total is! int ||
        skip is! int ||
        limit is! int) {
      throw const FormatException(
        'Invalid products response',
      );
    }

    return ProductsPage(
      products: items.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
            'Invalid product object',
          );
        }

        return ProductModel.fromJson(item);
      }).toList(),
      total: total,
      skip: skip,
      limit: limit,
    );
  }
}

class ProductsRemoteDataSource {
  final Dio _dio;

ProductsRemoteDataSource(this._dio);

  // Get products with pagination, search and sorting.
  Future<ProductsPage> fetchProducts({
    int limit = 20,
    int skip = 0,
    String query = '',
    String? category,
    ProductSort sort = ProductSort.none,
    CancelToken? cancelToken,
  }) {
    final searchQuery = query.trim();
    final selectedCategory = category?.trim() ?? '';

    if (limit < 0 || skip < 0) {
      throw ArgumentError('Invalid pagination values');
    }

    if (searchQuery.isNotEmpty &&
        selectedCategory.isNotEmpty) {
      throw ArgumentError(
        'Search and category must be combined '
        'in the repository',
      );
    }

    return ApiErrorHandler.execute(() async {
      String endpoint = ApiEndpoints.products;

      final parameters = <String, dynamic>{
        'limit': limit,
        'skip': skip,
      };

      if (searchQuery.isNotEmpty) {
        endpoint = ApiEndpoints.searchProducts;
        parameters['q'] = searchQuery;
      } else if (selectedCategory.isNotEmpty) {
        endpoint = ApiEndpoints.productsByCategory(
          selectedCategory,
        );
      }

      if (sort.sortBy != null) {
        parameters['sortBy'] = sort.sortBy;
        parameters['order'] = sort.order;
      }

      final response = await _dio.get<dynamic>(
        endpoint,
        queryParameters: parameters,
        cancelToken: cancelToken,
      );

      return ProductsPage.fromJson(
        _asJsonObject(response.data),
      );
    });
  }

  // Get a single product.
  Future<ProductModel> fetchProductById(
    int id, {
    CancelToken? cancelToken,
  }) {
    return ApiErrorHandler.execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.productById(id),
        cancelToken: cancelToken,
      );

      return ProductModel.fromJson(
        _asJsonObject(response.data),
      );
    });
  }

  // Get all product categories.
  Future<List<CategoryModel>> fetchCategories({
    CancelToken? cancelToken,
  }) {
    return ApiErrorHandler.execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.categories,
        cancelToken: cancelToken,
      );

      final data = response.data;

      if (data is! List) {
        throw const FormatException(
          'Invalid categories response',
        );
      }

      return data.map((item) {
        return CategoryModel.fromJson(
          _asJsonObject(item),
        );
      }).toList();
    });
  }

  // Simulate adding a product.
  Future<void> addProduct(
    ProductModel product,
  ) {
    return ApiErrorHandler.execute<void>(() async {
      final data = product.toJson()..remove('id');

      await _dio.post<dynamic>(
        ApiEndpoints.addProduct,
        data: data,
      );
    });
  }

  // Simulate updating a remote product.
  Future<void> updateProduct(
    ProductModel product,
  ) {
    final id = product.remoteId;

    if (id == null) {
      throw ArgumentError(
        'Product has no remote ID',
      );
    }

    return ApiErrorHandler.execute<void>(() async {
      final data = product.toJson()..remove('id');

      await _dio.put<dynamic>(
        ApiEndpoints.productById(id),
        data: data,
      );
    });
  }

  // Simulate deleting a remote product.
  Future<void> deleteProduct(int id) {
    return ApiErrorHandler.execute<void>(() async {
      await _dio.delete<dynamic>(
        ApiEndpoints.productById(id),
      );
    });
  }

  // Validate JSON objects.
  Map<String, dynamic> _asJsonObject(
    dynamic data,
  ) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid JSON response',
      );
    }

    return data;
  }
}