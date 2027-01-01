import 'package:dio/dio.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_error_handler.dart';
import '../models/user_model.dart';

enum UserSort {
  none(null, null),
  nameAsc('firstName', 'asc'),
  nameDesc('firstName', 'desc'),
  ageAsc('age', 'asc'),
  ageDesc('age', 'desc');

  const UserSort(this.sortBy, this.order);

  final String? sortBy;
  final String? order;
}

class UsersPage {
  final List<UserModel> users;
  final int total;
  final int skip;
  final int limit;

  UsersPage({
    required List<UserModel> users,
    required this.total,
    required this.skip,
    required this.limit,
  }) : users = List.unmodifiable(users);

  int get nextSkip => skip + users.length;

  bool get hasMore =>
      users.isNotEmpty && nextSkip < total;

  factory UsersPage.fromJson(
    Map<String, dynamic> json,
  ) {
    final items = json['users'];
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
        'Invalid users response',
      );
    }

    return UsersPage(
      users: items.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
            'Invalid user object',
          );
        }

        return UserModel.fromJson(item);
      }).toList(),
      total: total,
      skip: skip,
      limit: limit,
    );
  }
}

class UsersRemoteDataSource {
  final Dio _dio;

  UsersRemoteDataSource(this._dio);

  static const String _selectedFields =
      'id,firstName,lastName,username,email,phone,'
      'gender,age,image,role,address,company';

  // Get users with pagination, search and filters.
  Future<UsersPage> fetchUsers({
    int limit = 20,
    int skip = 0,
    String query = '',
    String? gender,
    String? role,
    UserSort sort = UserSort.none,
    CancelToken? cancelToken,
  }) {
    if (limit < 0 || skip < 0) {
      throw ArgumentError('Invalid pagination values');
    }

    final searchQuery = query.trim();

    final selectedGender =
        gender?.trim().toLowerCase() ?? '';

    final selectedRole =
        role?.trim().toLowerCase() ?? '';

    final activeFilters = [
      searchQuery,
      selectedGender,
      selectedRole,
    ].where((value) => value.isNotEmpty).length;

    if (activeFilters > 1) {
      throw ArgumentError(
        'Multiple filters must be combined '
        'in the repository',
      );
    }

    return ApiErrorHandler.execute(() async {
      String endpoint = ApiEndpoints.users;

      final parameters = <String, dynamic>{
        'limit': limit,
        'skip': skip,
        'select': _selectedFields,
      };

      // Search users.
      if (searchQuery.isNotEmpty) {
        endpoint = ApiEndpoints.searchUsers;

        parameters['q'] = searchQuery;
      }

      // Filter by gender.
      else if (selectedGender.isNotEmpty) {
        endpoint = ApiEndpoints.filterUsers;

        parameters['key'] = 'gender';
        parameters['value'] = selectedGender;
      }

      // Filter by role.
      else if (selectedRole.isNotEmpty) {
        endpoint = ApiEndpoints.filterUsers;

        parameters['key'] = 'role';
        parameters['value'] = selectedRole;
      }

      // Sort users.
      if (sort.sortBy != null) {
        parameters['sortBy'] = sort.sortBy;
        parameters['order'] = sort.order;
      }

      final response = await _dio.get<dynamic>(
        endpoint,
        queryParameters: parameters,
        cancelToken: cancelToken,
      );

      return UsersPage.fromJson(
        _asJsonObject(response.data),
      );
    });
  }

  // Get a single user.
  Future<UserModel> fetchUserById(
    int id, {
    CancelToken? cancelToken,
  }) {
    return ApiErrorHandler.execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.userById(id),
        queryParameters: {
          'select': _selectedFields,
        },
        cancelToken: cancelToken,
      );

      return UserModel.fromJson(
        _asJsonObject(response.data),
      );
    });
  }

  // Simulate adding a user.
  Future<void> addUser(UserModel user) {
    return ApiErrorHandler.execute<void>(() async {
      final data = user.toJson()..remove('id');

      await _dio.post<dynamic>(
        ApiEndpoints.addUser,
        data: data,
      );
    });
  }

  // Simulate updating a remote user.
  Future<void> updateUser(UserModel user) {
    final id = user.remoteId;

    if (id == null) {
      throw ArgumentError(
        'User has no remote ID',
      );
    }

    return ApiErrorHandler.execute<void>(() async {
      final data = user.toJson()..remove('id');

      await _dio.put<dynamic>(
        ApiEndpoints.userById(id),
        data: data,
      );
    });
  }

  // Simulate deleting a remote user.
  Future<void> deleteUser(int id) {
    return ApiErrorHandler.execute<void>(() async {
      await _dio.delete<dynamic>(
        ApiEndpoints.userById(id),
      );
    });
  }

  // Validate JSON response.
  Map<String, dynamic> _asJsonObject(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid JSON response',
      );
    }

    return data;
  }
}