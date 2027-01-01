import 'dart:math';

import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';

import '../../../users/data/models/user_model.dart';
import '../../../users/data/repositories/users_repository.dart';

import '../dao/todo_override_dao.dart';
import '../datasources/todos_remote_datasource.dart';
import '../models/todo_model.dart';

// Todos load result.

class TodosLoadResult {
  final List<TodoModel> items;
  final ApiErrorType? remoteError;

  TodosLoadResult({
    required List<TodoModel> items,
    this.remoteError,
  }) : items = List<TodoModel>.unmodifiable(items);

  bool get isPartial => remoteError != null;
}

// Todos repository.

class TodosRepository {
  final TodosRemoteDataSource _remoteDataSource;
  final TodoOverrideDao _todoOverrideDao;
  final UsersRepository _usersRepository;

  final int accountId;

  TodosRepository(
    this._remoteDataSource,
    this._todoOverrideDao,
    this._usersRepository, {
    required this.accountId,
  }) {
    if (accountId <= 0 ||
        _usersRepository.accountId != accountId) {
      throw ArgumentError(
        'Invalid repository account',
      );
    }
  }

  static final RegExp _remoteKeyPattern = RegExp(
    r'^remote:[1-9]\d*$',
  );

  static final RegExp _localKeyPattern = RegExp(
    r'^local:[a-zA-Z0-9_-]+$',
  );

  // Fetch all todos and merge local overrides.

  Future<TodosLoadResult> fetchTodos({
    CancelToken? cancelToken,
  }) async {
    _checkCancellation(cancelToken);

    List<TodoModel> remoteTodos = const [];
    ApiErrorType? remoteError;

    try {
      remoteTodos = await _remoteDataSource.fetchTodos(
        cancelToken: cancelToken,
      );
    } on ApiException catch (error) {
      if (error.type == ApiErrorType.connection ||
          error.type == ApiErrorType.timeout ||
          error.type == ApiErrorType.server) {
        remoteError = error.type;
      } else {
        rethrow;
      }
    }

    _checkCancellation(cancelToken);

    final overrides = await _todoOverrideDao.getAll(
      accountId: accountId,
    );

    _checkCancellation(cancelToken);

    final todos = _mergeTodos(
      remoteTodos,
      overrides,
    );

    return TodosLoadResult(
      items: todos,
      remoteError: remoteError,
    );
  }

  // Merge remote todos with local modifications.

  List<TodoModel> _mergeTodos(
    List<TodoModel> remoteTodos,
    List<TodoOverride> overrides,
  ) {
    final merged = <TodoModel>[];
    final processedKeys = <String>{};

    // Local records have priority.

    for (final override in overrides) {
      processedKeys.add(override.recordKey);

      final todo = override.todo;

      if (!override.isDeleted && todo != null) {
        merged.add(todo);
      }
    }

    // Add remote records without local overrides.

    for (final todo in remoteTodos) {
      if (processedKeys.add(todo.recordKey)) {
        merged.add(todo);
      }
    }

    return merged;
  }

  // Fetch a single todo by its record key.

  Future<TodoModel> getTodoByKey(
    String recordKey, {
    CancelToken? cancelToken,
  }) async {
    _checkCancellation(cancelToken);

    if (!_isValidKey(recordKey)) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }

    final override = await _todoOverrideDao.getByKey(
      accountId: accountId,
      recordKey: recordKey,
    );

    _checkCancellation(cancelToken);

    if (override != null) {
      if (override.isDeleted) {
        throw const ApiException(
          type: ApiErrorType.notFound,
        );
      }

      final todo = override.todo;

      if (todo == null) {
        throw const ApiException(
          type: ApiErrorType.unknown,
        );
      }

      return todo;
    }

    if (_localKeyPattern.hasMatch(recordKey)) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    final id = int.tryParse(
      recordKey.substring('remote:'.length),
    );

    if (id == null || id <= 0) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }

    return _remoteDataSource.fetchTodoById(
      id,
      cancelToken: cancelToken,
    );
  }

  // Fetch assigned user.

  Future<UserModel> getUserByKey(
    String userKey, {
    CancelToken? cancelToken,
  }) async {
    return _validateUser(
      userKey,
      cancelToken: cancelToken,
    );
  }

  // Create a new local todo.

  Future<TodoModel> createTodo({
    required String title,
    required String userKey,
    bool completed = false,
    CancelToken? cancelToken,
  }) async {
    final normalizedTitle = _validateTitle(title);

    await _validateUser(
      userKey,
      cancelToken: cancelToken,
    );

    _checkCancellation(cancelToken);

    final todo = TodoModel(
      recordKey: _generateLocalKey(),
      remoteId: null,
      userKey: userKey,
      title: normalizedTitle,
      completed: completed,
    );

    await _todoOverrideDao.saveTodo(
      accountId: accountId,
      todo: todo,
    );

    return todo;
  }

  // Update an existing todo.

  Future<TodoModel> updateTodo({
    required TodoModel original,
    required String title,
    required String userKey,
    required bool completed,
    CancelToken? cancelToken,
  }) async {
    final normalizedTitle = _validateTitle(title);

    final current = await _getCurrentTodo(original);

    _checkCancellation(cancelToken);

    // Validate the user only when reassigned.

    if (current.userKey != userKey) {
      await _validateUser(
        userKey,
        cancelToken: cancelToken,
      );
    }

    _checkCancellation(cancelToken);

    final updated = current.copyWith(
      title: normalizedTitle,
      userKey: userKey,
      completed: completed,
    );

    await _todoOverrideDao.saveTodo(
      accountId: accountId,
      todo: updated,
    );

    return updated;
  }

  // Set todo completion status.

  Future<TodoModel> setCompleted({
    required TodoModel todo,
    required bool completed,
  }) async {
    final current = await _getCurrentTodo(todo);

    if (current.completed == completed) {
      return current;
    }

    final updated = current.copyWith(
      completed: completed,
    );

    await _todoOverrideDao.saveTodo(
      accountId: accountId,
      todo: updated,
    );

    return updated;
  }

  // Delete a todo.

  Future<void> deleteTodo(
    TodoModel todo,
  ) async {
    final current = await _getCurrentTodo(todo);

    await _todoOverrideDao.deleteTodo(
      accountId: accountId,
      todo: current,
    );
  }

  // Read the latest locally saved version.

  Future<TodoModel> _getCurrentTodo(
    TodoModel todo,
  ) async {
    final override = await _todoOverrideDao.getByKey(
      accountId: accountId,
      recordKey: todo.recordKey,
    );

    if (override != null) {
      if (override.isDeleted) {
        throw const ApiException(
          type: ApiErrorType.notFound,
        );
      }

      final current = override.todo;

      if (current == null) {
        throw const ApiException(
          type: ApiErrorType.unknown,
        );
      }

      return current;
    }

    if (todo.isLocalOnly) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    // Use the already loaded remote todo.

    return todo;
  }

  // Validate the assigned user.

  Future<UserModel> _validateUser(
    String userKey, {
    CancelToken? cancelToken,
  }) async {
    _checkCancellation(cancelToken);

    if (!_isValidKey(userKey)) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }

    final user = await _usersRepository.getUserByKey(
      userKey,
      cancelToken: cancelToken,
    );

    _checkCancellation(cancelToken);

    if (user.recordKey != userKey) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    return user;
  }

  // Validate todo title.

  String _validateTitle(String title) {
    final value = title.trim();

    if (value.isEmpty) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }

    return value;
  }

  // Validate record keys.

  bool _isValidKey(String key) {
    return _remoteKeyPattern.hasMatch(key) ||
        _localKeyPattern.hasMatch(key);
  }

  // Generate a unique local record key.

  String _generateLocalKey() {
    final random = Random.secure();

    final value = List.generate(
      16,
      (_) => random
          .nextInt(256)
          .toRadixString(16)
          .padLeft(2, '0'),
    ).join();

    return 'local:$value';
  }

  // Check request cancellation.

  void _checkCancellation(
    CancelToken? cancelToken,
  ) {
    if (cancelToken?.isCancelled == true) {
      throw const ApiException(
        type: ApiErrorType.cancelled,
      );
    }
  }
}