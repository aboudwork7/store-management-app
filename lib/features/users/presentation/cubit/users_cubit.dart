import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/datasources/users_remote_datasource.dart';
import '../../data/models/address_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/users_repository.dart';
import 'users_state.dart';

class UsersCubit extends Cubit<UsersState> {
  final UsersRepository _repository;

  static const int _pageSize = 20;

  Timer? _searchDebounce;
  CancelToken? _requestToken;

  UsersCubit(this._repository)
      : super(UsersState());

  Future<void> initialize() {
    return loadUsers();
  }

  Future<void> loadUsers() {
    return _loadFirstPage();
  }

  Future<void> refresh() {
    return _loadFirstPage(
      keepUsers: state.status == UsersStatus.success,
    );
  }

  // Search with debounce.
  void onSearchChanged(String value) {
    if (isClosed) return;

    final query = value.trim();

    if (query == state.query) return;

    _cancelDebounce();
    _cancelRequest();

    emit(_resetUsersState(query: query));

    _searchDebounce = Timer(
      const Duration(milliseconds: 400),
      () {
        _searchDebounce = null;

        if (!isClosed) {
          unawaited(loadUsers());
        }
      },
    );
  }

  // Filter by gender.
  Future<void> setGender(String? gender) {
    final value = gender?.trim().toLowerCase() ?? '';

    if (isClosed || value == state.gender) {
      return Future<void>.value();
    }

    return _loadFirstPage(gender: value);
  }

  // Filter by role.
  Future<void> setRole(String? role) {
    final value = role?.trim().toLowerCase() ?? '';

    if (isClosed || value == state.role) {
      return Future<void>.value();
    }

    return _loadFirstPage(role: value);
  }

  // Sort users.
  Future<void> setSort(UserSort sort) {
    if (isClosed || sort == state.sort) {
      return Future<void>.value();
    }

    return _loadFirstPage(sort: sort);
  }

  // Clear search and filters.
  Future<void> clearFilters() {
    return _loadFirstPage(
      query: '',
      gender: '',
      role: '',
      sort: UserSort.none,
    );
  }

  // Load the first page.
  Future<void> _loadFirstPage({
    String? query,
    String? gender,
    String? role,
    UserSort? sort,
    bool keepUsers = false,
  }) async {
    if (isClosed) return;

    _cancelDebounce();
    _cancelRequest();

    final token = CancelToken();
    _requestToken = token;

    if (keepUsers) {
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
        _resetUsersState(
          query: query,
          gender: gender,
          role: role,
          sort: sort,
        ),
      );
    }

    try {
      final page = await _repository.fetchUsers(
        limit: _pageSize,
        skip: 0,
        query: state.query,
        gender: state.gender,
        role: state.role,
        sort: state.sort,
        cancelToken: token,
      );

      if (!_isCurrentRequest(token)) return;

      emit(
        state.copyWith(
          status: UsersStatus.success,
          users: page.users,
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
      if (!_isCurrentRequest(token)) return;

      emit(
        state.copyWith(
          status: keepUsers
              ? UsersStatus.success
              : UsersStatus.failure,
          isRefreshing: false,
          isLoadingMore: false,
          errorType: _mapError(error),
        ),
      );
    }
  }

  // Load more users.
  Future<void> loadMore() async {
    if (isClosed ||
        state.status != UsersStatus.success ||
        state.isLoadingMore ||
        state.isRefreshing ||
        !state.hasMore ||
        _searchDebounce != null) {
      return;
    }

    _cancelRequest();

    final token = CancelToken();
    _requestToken = token;

    final offset = state.nextSkip;

    emit(
      state.copyWith(
        isLoadingMore: true,
        clearLoadMoreError: true,
      ),
    );

    try {
      final page = await _repository.fetchUsers(
        limit: _pageSize,
        skip: offset,
        query: state.query,
        gender: state.gender,
        role: state.role,
        sort: state.sort,
        cancelToken: token,
      );

      if (!_isCurrentRequest(token)) return;

      final merged = <String, UserModel>{
        for (final user in state.users)
          user.recordKey: user,
        for (final user in page.users)
          user.recordKey: user,
      };

      emit(
        state.copyWith(
          users: merged.values.toList(),
          total: page.total,
          nextSkip: page.nextSkip,
          hasMore:
              page.hasMore && page.nextSkip > offset,
          isLoadingMore: false,
          clearLoadMoreError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentRequest(token)) return;

      emit(
        state.copyWith(
          isLoadingMore: false,
          loadMoreErrorType: _mapError(error),
        ),
      );
    }
  }

  UsersState _resetUsersState({
    String? query,
    String? gender,
    String? role,
    UserSort? sort,
  }) {
    return state.copyWith(
      status: UsersStatus.loading,
      users: const [],
      query: query,
      gender: gender,
      role: role,
      sort: sort,
      total: 0,
      nextSkip: 0,
      hasMore: false,
      isLoadingMore: false,
      isRefreshing: false,
      clearError: true,
      clearLoadMoreError: true,
    );
  }

  bool _isCurrentRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_requestToken, token);
  }

  void _cancelRequest() {
    _requestToken?.cancel();
    _requestToken = null;
  }

  void _cancelDebounce() {
    _searchDebounce?.cancel();
    _searchDebounce = null;
  }

  @override
  Future<void> close() {
    _cancelDebounce();
    _cancelRequest();

    return super.close();
  }
}

// User details, add, update and delete.
class UserDetailsCubit extends Cubit<UserDetailsState> {
  final UsersRepository _repository;

  String? _recordKey;
  CancelToken? _requestToken;

  UserDetailsCubit(
    this._repository, {
    UserModel? initialUser,
  })  : _recordKey = initialUser?.recordKey,
        super(
          UserDetailsState(
            user: initialUser,
            status: initialUser == null
                ? UserDetailsStatus.initial
                : UserDetailsStatus.success,
          ),
        );

  // Load user details.
  Future<void> loadUser(String recordKey) async {
    if (isClosed || state.isBusy) return;

    _recordKey = recordKey;

    _requestToken?.cancel();

    final token = CancelToken();
    _requestToken = token;

    emit(
      state.copyWith(
        status: UserDetailsStatus.loading,
        action: UserAction.none,
        actionStatus: UserActionStatus.idle,
        clearUser: true,
        clearError: true,
        clearActionError: true,
      ),
    );

    try {
      final user = await _repository.getUserByKey(
        recordKey,
        cancelToken: token,
      );

      if (!_isCurrentRequest(token)) return;

      emit(
        state.copyWith(
          status: UserDetailsStatus.success,
          user: user,
          clearError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentRequest(token)) return;

      emit(
        state.copyWith(
          status: UserDetailsStatus.failure,
          errorType: _mapError(error),
        ),
      );
    }
  }

  // Retry loading user details.
  Future<void> retry() async {
    final recordKey = _recordKey;

    if (recordKey != null) {
      await loadUser(recordKey);
    }
  }

  // Add user.
  Future<bool> addUser({
    required String firstName,
    required String lastName,
    required String email,
    String username = '',
    String phone = '',
    String gender = '',
    int? age,
    String image = '',
    String role = 'user',
    AddressModel address = const AddressModel(),
    String companyName = '',
    String jobTitle = '',
    String department = '',
  }) {
    return _runAction(
      UserAction.add,
      () => _repository.addUser(
        firstName: firstName,
        lastName: lastName,
        email: email,
        username: username,
        phone: phone,
        gender: gender,
        age: age,
        image: image,
        role: role,
        address: address,
        companyName: companyName,
        jobTitle: jobTitle,
        department: department,
      ),
    );
  }

  // Update user.
  Future<bool> updateUser(UserModel user) {
    final currentUser = state.user;

    if (currentUser == null ||
        currentUser.recordKey != user.recordKey) {
      return Future<bool>.value(false);
    }

    return _runAction(
      UserAction.update,
      () => _repository.updateUser(user),
    );
  }

  // Delete user.
  Future<bool> deleteUser() {
    final user = state.user;

    if (user == null) {
      return Future<bool>.value(false);
    }

    return _runAction(
      UserAction.delete,
      () async {
        await _repository.deleteUser(user);

        return null;
      },
    );
  }

  // Execute user operations.
  Future<bool> _runAction(
    UserAction action,
    Future<UserModel?> Function() operation,
  ) async {
    if (isClosed ||
        state.isBusy ||
        state.status == UserDetailsStatus.loading) {
      return false;
    }

    _requestToken?.cancel();
    _requestToken = null;

    emit(
      state.copyWith(
        action: action,
        actionStatus: UserActionStatus.running,
        clearActionError: true,
      ),
    );

    try {
      final user = await operation();

      if (isClosed) return true;

      final isDeleted = action == UserAction.delete;

      _recordKey = isDeleted
          ? null
          : user?.recordKey ?? _recordKey;

      emit(
        state.copyWith(
          status: isDeleted
              ? UserDetailsStatus.deleted
              : UserDetailsStatus.success,
          user: user,
          clearUser: isDeleted,
          actionStatus: UserActionStatus.success,
          clearError: true,
          clearActionError: true,
        ),
      );

      return true;
    } catch (error) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          actionStatus: UserActionStatus.failure,
          actionErrorType: _mapError(error),
        ),
      );

      return false;
    }
  }

  void resetAction() {
    if (isClosed || state.isBusy) return;

    emit(
      state.copyWith(
        action: UserAction.none,
        actionStatus: UserActionStatus.idle,
        clearActionError: true,
      ),
    );
  }

  bool _isCurrentRequest(CancelToken token) {
    return !isClosed &&
        !token.isCancelled &&
        identical(_requestToken, token);
  }

  @override
  Future<void> close() {
    _requestToken?.cancel();
    _requestToken = null;

    return super.close();
  }
}

ApiErrorType _mapError(Object error) {
  if (error is ApiException) {
    return error.type;
  }

  return ApiErrorType.unknown;
}