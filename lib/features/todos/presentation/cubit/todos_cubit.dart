import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/exceptions.dart';

import '../../data/models/todo_model.dart';
import '../../data/repositories/todos_repository.dart';

import 'todos_state.dart';

class TodosCubit extends Cubit<TodosState> {
  final TodosRepository _repository;

  CancelToken? _loadToken;
  CancelToken? _actionToken;

  TodosCubit(this._repository)
      : super(TodosState());

  // Initialize todos.

  Future<void> initialize() {
    return loadTodos();
  }

  // Load all todos.

  Future<void> loadTodos({
    bool keepExisting = false,
  }) async {
    if (isClosed || state.isBusy) {
      return;
    }

    _loadToken?.cancel();

    final token = CancelToken();
    _loadToken = token;

    final retainData = keepExisting &&
        (state.isSuccess || state.todos.isNotEmpty);

    emit(
      state.copyWith(
        status: retainData
            ? TodosStatus.success
            : TodosStatus.loading,

        isRefreshing: retainData,

        clearError: true,

        clearRemoteError: !retainData,
      ),
    );

    try {
      final result = await _repository.fetchTodos(
        cancelToken: token,
      );

      if (!_isActiveLoad(token)) {
        return;
      }

      emit(
        state.copyWith(
          status: TodosStatus.success,

          todos: result.items,

          remoteError: result.remoteError,

          clearRemoteError: !result.isPartial,

          clearError: true,

          isRefreshing: false,
        ),
      );
    } catch (error) {
      if (!_isActiveLoad(token)) {
        return;
      }

      emit(
        state.copyWith(
          status: TodosStatus.failure,

          errorType: _mapError(error),

          isRefreshing: false,
        ),
      );
    } finally {
      if (identical(_loadToken, token)) {
        _loadToken = null;
      }
    }
  }

  // Refresh todos.

  Future<void> refreshTodos() {
    return loadTodos(
      keepExisting: true,
    );
  }

  // Search todos locally.

  void setQuery(String query) {
    if (isClosed) return;

    if (state.query == query) {
      return;
    }

    emit(
      state.copyWith(query: query),
    );
  }

  // Filter todos by completion status.

  void setStatusFilter(
    TodoStatusFilter filter,
  ) {
    if (isClosed) return;

    if (state.statusFilter == filter) {
      return;
    }

    emit(
      state.copyWith(
        statusFilter: filter,
      ),
    );
  }

  // Filter todos by assigned user.

  void setUserFilter(String? userKey) {
    if (isClosed) return;

    final value = userKey?.trim();

    if (value == null || value.isEmpty) {
      emit(
        state.copyWith(
          clearUserFilter: true,
        ),
      );

      return;
    }

    if (state.userKeyFilter == value) {
      return;
    }

    emit(
      state.copyWith(
        userKeyFilter: value,
      ),
    );
  }

  // Clear search and all filters.

  void clearFilters() {
    if (isClosed) return;

    emit(
      state.copyWith(
        query: '',

        statusFilter: TodoStatusFilter.all,

        clearUserFilter: true,
      ),
    );
  }

  // Create a new todo.

  Future<TodoModel?> createTodo({
    required String title,
    required String userKey,
    bool completed = false,
  }) {
    return _runAction(
      action: TodoAction.create,

      operation: (token) {
        return _repository.createTodo(
          title: title,
          userKey: userKey,
          completed: completed,
          cancelToken: token,
        );
      },
    );
  }

  // Update an existing todo.

  Future<TodoModel?> updateTodo({
    required TodoModel original,
    required String title,
    required String userKey,
    required bool completed,
  }) {
    return _runAction(
      action: TodoAction.update,

      targetKey: original.recordKey,

      operation: (token) {
        return _repository.updateTodo(
          original: original,
          title: title,
          userKey: userKey,
          completed: completed,
          cancelToken: token,
        );
      },
    );
  }

  // Change completion status.

  Future<TodoModel?> setCompleted(
    TodoModel todo,
    bool completed,
  ) {
    return _runAction(
      action: TodoAction.changeCompletion,

      targetKey: todo.recordKey,

      operation: (_) {
        return _repository.setCompleted(
          todo: todo,
          completed: completed,
        );
      },
    );
  }

  // Delete a todo.

  Future<bool> deleteTodo(TodoModel todo) async {
    final result = await _runAction(
      action: TodoAction.delete,

      targetKey: todo.recordKey,

      operation: (_) async {
        await _repository.deleteTodo(todo);

        return todo;
      },
    );

    return result != null;
  }

  // Execute a todo action.

  Future<TodoModel?> _runAction({
    required TodoAction action,
    String? targetKey,

    required Future<TodoModel> Function(
      CancelToken token,
    ) operation,
  }) async {
    // Prevent overlapping operations.

    if (isClosed ||
        state.isBusy ||
        state.isLoading ||
        state.isRefreshing) {
      return null;
    }

    final token = CancelToken();
    _actionToken = token;

    emit(
      state
          .copyWith(clearAction: true)
          .copyWith(
            actionStatus: TodoActionStatus.loading,

            action: action,

            actionTargetKey: targetKey,
          ),
    );

    try {
      final result = await operation(token);

      if (!_isActiveAction(token)) {
        return null;
      }

      final updatedTodos = _applyAction(
        action,
        result,
      );

      emit(
        state.copyWith(
          todos: updatedTodos,

          actionStatus: TodoActionStatus.success,

          actionTodo: result,

          clearActionError: true,
        ),
      );

      return result;
    } catch (error) {
      if (!_isActiveAction(token)) {
        return null;
      }

      emit(
        state.copyWith(
          actionStatus: TodoActionStatus.failure,

          actionError: _mapError(error),
        ),
      );

      return null;
    } finally {
      if (identical(_actionToken, token)) {
        _actionToken = null;
      }
    }
  }

  // Update the list after successful actions.

  List<TodoModel> _applyAction(
    TodoAction action,
    TodoModel todo,
  ) {
    final todos = List<TodoModel>.of(
      state.todos,
    );

    if (action == TodoAction.delete) {
      todos.removeWhere(
        (item) =>
            item.recordKey == todo.recordKey,
      );

      return todos;
    }

    final index = todos.indexWhere(
      (item) =>
          item.recordKey == todo.recordKey,
    );

    if (index >= 0) {
      todos[index] = todo;
    } else {
      todos.insert(0, todo);
    }

    return todos;
  }

  // Clear previous action state.

  void clearAction() {
    if (isClosed || state.isBusy) {
      return;
    }

    emit(
      state.copyWith(
        clearAction: true,
      ),
    );
  }

  // Validate active load request.

  bool _isActiveLoad(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_loadToken, token);
  }

  // Validate active action request.

  bool _isActiveAction(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_actionToken, token);
  }

  // Map exceptions to API error types.

  ApiErrorType _mapError(Object error) {
    if (error is ApiException) {
      return error.type;
    }

    if (error is DioException) {
      return ApiException
          .fromDioException(error)
          .type;
    }

    if (error is ArgumentError) {
      return ApiErrorType.validation;
    }

    return ApiErrorType.unknown;
  }

  // Cancel active requests when closing Cubit.

  @override
  Future<void> close() {
    _loadToken?.cancel();
    _actionToken?.cancel();

    return super.close();
  }
}