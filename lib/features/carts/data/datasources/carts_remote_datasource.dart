import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_error_handler.dart';

import '../models/cart_model.dart';

class CartsPage {
  final List<CartModel> carts;

  final int total;
  final int skip;
  final int limit;

  CartsPage({
    required List<CartModel> carts,
    required this.total,
    required this.skip,
    required this.limit,
  }) : carts = List.unmodifiable(carts);

  int get nextSkip => skip + carts.length;

  bool get hasMore =>
      carts.isNotEmpty && nextSkip < total;

  factory CartsPage.fromJson(
    Map<String, dynamic> json,
  ) {
    final items = json['carts'];
    final total = json['total'];
    final skip = json['skip'];
    final limit = json['limit'];

    if (items is! List ||
        total is! int ||
        skip is! int ||
        limit is! int ||
        total < 0 ||
        skip < 0 ||
        limit < 0) {
      throw const FormatException(
        'Invalid carts response',
      );
    }

    return CartsPage(
      carts: items.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
            'Invalid cart object',
          );
        }

        return CartModel.fromJson(item);
      }).toList(),
      total: total,
      skip: skip,
      limit: limit,
    );
  }
}

class CartsRemoteDataSource {
  final Dio _dio;

  CartsRemoteDataSource(this._dio);

  // Get carts with pagination.
  Future<CartsPage> fetchCarts({
    int limit = 20,
    int skip = 0,
    CancelToken? cancelToken,
  }) {
    if (limit < 0 || skip < 0) {
      throw ArgumentError(
        'Invalid pagination values',
      );
    }

    return ApiErrorHandler.execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.carts,
        queryParameters: {
          'limit': limit,
          'skip': skip,
        },
        cancelToken: cancelToken,
      );

      return CartsPage.fromJson(
        _asJsonObject(response.data),
      );
    });
  }

  // Get a single cart by ID.
  Future<CartModel> fetchCartById(
    int id, {
    CancelToken? cancelToken,
  }) {
    if (id <= 0) {
      throw ArgumentError('Invalid cart ID');
    }

    return ApiErrorHandler.execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.cartById(id),
        cancelToken: cancelToken,
      );

      return CartModel.fromJson(
        _asJsonObject(response.data),
      );
    });
  }

  // Get carts belonging to a specific user.
  Future<CartsPage> fetchCartsByUser(
    int userId, {
    CancelToken? cancelToken,
  }) {
    if (userId <= 0) {
      throw ArgumentError('Invalid user ID');
    }

    return ApiErrorHandler.execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.cartsByUser(userId),
        cancelToken: cancelToken,
      );

      return CartsPage.fromJson(
        _asJsonObject(response.data),
      );
    });
  }

  // Validate JSON response.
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