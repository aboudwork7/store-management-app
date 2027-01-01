import 'package:equatable/equatable.dart';

import '../../../../core/errors/exceptions.dart';

import '../../data/models/todo_model.dart';

// Todos loading status.

enum TodosStatus {
  initial,
  loading,
  success,
  failure,
}

// Todo action status.

enum TodoActionStatus {
  idle,
  loading,
  success,
  failure,
}

// Available todo actions.

enum TodoAction {
  create,
  update,
  delete,
  changeCompletion,
}

// Todo completion filter.

enum TodoStatusFilter {
  all,
  completed,
  pending,
}

// Todos state.

class TodosState extends Equatable {
  final TodosStatus status;
  final TodoActionStatus actionStatus;

  final List<TodoModel> todos;

  final String query;
  final String? userKeyFilter;
  final TodoStatusFilter statusFilter;

  final ApiErrorType? errorType;
  final ApiErrorType? remoteError;
  final ApiErrorType? actionError;

  final TodoAction? action;
  final String? actionTargetKey;
  final TodoModel? actionTodo;

  final bool isRefreshing;

  TodosState({
    this.status = TodosStatus.initial,
    this.actionStatus = TodoActionStatus.idle,
    List<TodoModel> todos = const [],
    this.query = '',
    this.userKeyFilter,
    this.statusFilter = TodoStatusFilter.all,
    this.errorType,
    this.remoteError,
    this.actionError,
    this.action,
    this.actionTargetKey,
    this.actionTodo,
    this.isRefreshing = false,
  }) : todos = List<TodoModel>.unmodifiable(todos);

  // Loading getters.

  bool get isInitial =>
      status == TodosStatus.initial;

  bool get isLoading =>
      status == TodosStatus.loading;

  bool get isSuccess =>
      status == TodosStatus.success;

  bool get isFailure =>
      status == TodosStatus.failure;

  // Action getters.

  bool get isBusy =>
      actionStatus == TodoActionStatus.loading;

  bool get isCreating =>
      isBusy && action == TodoAction.create;

  bool get isUpdating =>
      isBusy && action == TodoAction.update;

  bool get isDeleting =>
      isBusy && action == TodoAction.delete;

  bool get isChangingCompletion =>
      isBusy && action == TodoAction.changeCompletion;

  // Partial data status.

  bool get isPartial => remoteError != null;

  // Statistics.

  int get totalTodos => todos.length;

  int get completedTodos => todos
      .where((todo) => todo.completed)
      .length;

  int get pendingTodos =>
      totalTodos - completedTodos;

  double get completionRate {
    if (totalTodos == 0) {
      return 0;
    }

    return completedTodos / totalTodos;
  }

  // Check active filters.

  bool get hasFilters {
    return query.trim().isNotEmpty ||
        userKeyFilter != null ||
        statusFilter != TodoStatusFilter.all;
  }

  // Filter visible todos.

  List<TodoModel> get filteredTodos {
    final normalizedQuery =
        query.trim().toLowerCase();

    final result = todos.where((todo) {
      // Filter by search query.

      if (normalizedQuery.isNotEmpty &&
          !todo.title
              .toLowerCase()
              .contains(normalizedQuery)) {
        return false;
      }

      // Filter by assigned user.

      if (userKeyFilter != null &&
          todo.userKey != userKeyFilter) {
        return false;
      }

      // Filter by completion status.

      switch (statusFilter) {
        case TodoStatusFilter.completed:
          return todo.completed;

        case TodoStatusFilter.pending:
          return !todo.completed;

        case TodoStatusFilter.all:
          return true;
      }
    });

    return List<TodoModel>.unmodifiable(result);
  }

  int get filteredCount => filteredTodos.length;

  // Check whether a specific todo is being updated.

  bool isTodoBusy(String recordKey) {
    return isBusy && actionTargetKey == recordKey;
  }

  // Copy state.

  TodosState copyWith({
    TodosStatus? status,
    TodoActionStatus? actionStatus,

    List<TodoModel>? todos,

    String? query,
    String? userKeyFilter,
    TodoStatusFilter? statusFilter,

    ApiErrorType? errorType,
    ApiErrorType? remoteError,
    ApiErrorType? actionError,

    TodoAction? action,
    String? actionTargetKey,
    TodoModel? actionTodo,

    bool? isRefreshing,

    bool clearUserFilter = false,
    bool clearError = false,
    bool clearRemoteError = false,
    bool clearActionError = false,
    bool clearAction = false,
  }) {
    return TodosState(
      status: status ?? this.status,

      actionStatus: clearAction
          ? TodoActionStatus.idle
          : actionStatus ?? this.actionStatus,

      todos: todos ?? this.todos,

      query: query ?? this.query,

      userKeyFilter: clearUserFilter
          ? null
          : userKeyFilter ?? this.userKeyFilter,

      statusFilter:
          statusFilter ?? this.statusFilter,

      errorType: clearError
          ? null
          : errorType ?? this.errorType,

      remoteError: clearRemoteError
          ? null
          : remoteError ?? this.remoteError,

      actionError: clearAction || clearActionError
          ? null
          : actionError ?? this.actionError,

      action: clearAction
          ? null
          : action ?? this.action,

      actionTargetKey: clearAction
          ? null
          : actionTargetKey ?? this.actionTargetKey,

      actionTodo: clearAction
          ? null
          : actionTodo ?? this.actionTodo,

      isRefreshing:
          isRefreshing ?? this.isRefreshing,
    );
  }

  @override
  List<Object?> get props => [
        status,
        actionStatus,
        todos,
        query,
        userKeyFilter,
        statusFilter,
        errorType,
        remoteError,
        actionError,
        action,
        actionTargetKey,
        actionTodo,
        isRefreshing,
      ];
}