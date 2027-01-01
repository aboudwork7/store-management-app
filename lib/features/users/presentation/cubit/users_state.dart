import 'package:equatable/equatable.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/datasources/users_remote_datasource.dart';
import '../../data/models/user_model.dart';

enum UsersStatus {
  initial,
  loading,
  success,
  failure,
}

class UsersState extends Equatable {
  final UsersStatus status;

  final List<UserModel> users;

  final String query;
  final String gender;
  final String role;
  final UserSort sort;

  final int total;
  final int nextSkip;

  final bool hasMore;
  final bool isLoadingMore;
  final bool isRefreshing;

  final ApiErrorType? errorType;
  final ApiErrorType? loadMoreErrorType;

  UsersState({
    this.status = UsersStatus.initial,
    List<UserModel> users = const [],
    this.query = '',
    this.gender = '',
    this.role = '',
    this.sort = UserSort.none,
    this.total = 0,
    this.nextSkip = 0,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isRefreshing = false,
    this.errorType,
    this.loadMoreErrorType,
  }) : users = List.unmodifiable(users);

  UsersState copyWith({
    UsersStatus? status,
    List<UserModel>? users,
    String? query,
    String? gender,
    String? role,
    UserSort? sort,
    int? total,
    int? nextSkip,
    bool? hasMore,
    bool? isLoadingMore,
    bool? isRefreshing,
    ApiErrorType? errorType,
    ApiErrorType? loadMoreErrorType,
    bool clearError = false,
    bool clearLoadMoreError = false,
  }) {
    return UsersState(
      status: status ?? this.status,
      users: users ?? this.users,
      query: query ?? this.query,
      gender: gender ?? this.gender,
      role: role ?? this.role,
      sort: sort ?? this.sort,
      total: total ?? this.total,
      nextSkip: nextSkip ?? this.nextSkip,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore:
          isLoadingMore ?? this.isLoadingMore,
      isRefreshing:
          isRefreshing ?? this.isRefreshing,
      errorType:
          clearError ? null : errorType ?? this.errorType,
      loadMoreErrorType: clearLoadMoreError
          ? null
          : loadMoreErrorType ?? this.loadMoreErrorType,
    );
  }

  @override
  List<Object?> get props => [
        status,
        users,
        query,
        gender,
        role,
        sort,
        total,
        nextSkip,
        hasMore,
        isLoadingMore,
        isRefreshing,
        errorType,
        loadMoreErrorType,
      ];
}

enum UserDetailsStatus {
  initial,
  loading,
  success,
  failure,
  deleted,
}

enum UserAction {
  none,
  add,
  update,
  delete,
}

enum UserActionStatus {
  idle,
  running,
  success,
  failure,
}

class UserDetailsState extends Equatable {
  final UserDetailsStatus status;
  final UserModel? user;

  final UserAction action;
  final UserActionStatus actionStatus;

  final ApiErrorType? errorType;
  final ApiErrorType? actionErrorType;

  const UserDetailsState({
    this.status = UserDetailsStatus.initial,
    this.user,
    this.action = UserAction.none,
    this.actionStatus = UserActionStatus.idle,
    this.errorType,
    this.actionErrorType,
  });

  bool get isBusy =>
      actionStatus == UserActionStatus.running;

  bool get isSaving =>
      isBusy &&
      (action == UserAction.add ||
          action == UserAction.update);

  bool get isDeleting =>
      isBusy && action == UserAction.delete;

  UserDetailsState copyWith({
    UserDetailsStatus? status,
    UserModel? user,
    UserAction? action,
    UserActionStatus? actionStatus,
    ApiErrorType? errorType,
    ApiErrorType? actionErrorType,
    bool clearUser = false,
    bool clearError = false,
    bool clearActionError = false,
  }) {
    return UserDetailsState(
      status: status ?? this.status,
      user: clearUser ? null : user ?? this.user,
      action: action ?? this.action,
      actionStatus: actionStatus ?? this.actionStatus,
      errorType:
          clearError ? null : errorType ?? this.errorType,
      actionErrorType: clearActionError
          ? null
          : actionErrorType ?? this.actionErrorType,
    );
  }

  @override
  List<Object?> get props => [
        status,
        user,
        action,
        actionStatus,
        errorType,
        actionErrorType,
      ];
}