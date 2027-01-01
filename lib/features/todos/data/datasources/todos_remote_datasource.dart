import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../models/todo_model.dart';

class TodosRemoteDataSource {
  final Dio _dio;

  TodosRemoteDataSource(this._dio);

  static const String _endpoint = '/todos';

  // Fetch all todos.

  Future<List<TodoModel>> fetchTodos({
    CancelToken? cancelToken,
  }) async {
    return _fetchList(
      _endpoint,
      cancelToken: cancelToken,
    );
  }

  // Fetch todos by user ID.

  Future<List<TodoModel>> fetchTodosByUserId(
    int userId, {
    CancelToken? cancelToken,
  }) async {
    if (userId <= 0) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }

    return _fetchList(
      '$_endpoint/user/$userId',
      cancelToken: cancelToken,
    );
  }

  // Fetch a single todo.

  Future<TodoModel> fetchTodoById(
    int id, {
    CancelToken? cancelToken,
  }) async {
    if (id <= 0) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }

    try {
      final response = await _dio.get<dynamic>(
        '$_endpoint/$id',
        cancelToken: cancelToken,
      );

      final data = response.data;

      if (data is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid todo response',
        );
      }

      final todo = TodoModel.fromJson(data);

      if (todo.remoteId != id) {
        throw const FormatException(
          'Unexpected todo ID',
        );
      }

      return todo;
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    } on FormatException {
      throw const ApiException(
        type: ApiErrorType.unknown,
      );
    }
  }

  // Shared list request.

  Future<List<TodoModel>> _fetchList(
    String endpoint, {
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        endpoint,

        queryParameters: {
          'limit': 0,
          'skip': 0,
        },

        cancelToken: cancelToken,
      );

      final data = response.data;

      if (data is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid todos response',
        );
      }

      final items = data['todos'];

      if (items is! List) {
        throw const FormatException(
          'Invalid todos list',
        );
      }

      final todos = <TodoModel>[];

      for (final item in items) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
            'Invalid todo item',
          );
        }

        todos.add(
          TodoModel.fromJson(item),
        );
      }

      return List<TodoModel>.unmodifiable(todos);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    } on FormatException {
      throw const ApiException(
        type: ApiErrorType.unknown,
      );
    }
  }
}