import 'dart:math';

import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';
import '../dao/user_override_dao.dart';
import '../datasources/users_remote_datasource.dart';
import '../models/address_model.dart';
import '../models/user_model.dart';

class UsersRepository {
  final UsersRemoteDataSource _remoteDataSource;
  final UserOverrideDao _overrideDao;
  final int accountId;

  _UsersSnapshot? _snapshot;
  int _revision = 0;

  UsersRepository(
    this._remoteDataSource,
    this._overrideDao, {
    required this.accountId,
  });

  // Get users with local overrides.
  Future<UsersPage> fetchUsers({
    int limit = 20,
    int skip = 0,
    String query = '',
    String? gender,
    String? role,
    UserSort sort = UserSort.none,
    CancelToken? cancelToken,
  }) async {
    if (limit < 0 || skip < 0) {
      throw ArgumentError('Invalid pagination values');
    }

    _checkCancelled(cancelToken);

    final searchQuery = query.trim();

    final selectedGender =
        gender?.trim().toLowerCase() ?? '';

    final selectedRole =
        role?.trim().toLowerCase() ?? '';

    if (skip == 0) {
      _snapshot = null;
    }

    final cached = _snapshot;

    if (skip > 0 &&
        cached != null &&
        cached.query == searchQuery &&
        cached.gender == selectedGender &&
        cached.role == selectedRole &&
        cached.sort == sort) {
      return _paginate(
        cached.users,
        skip: skip,
        limit: limit,
      );
    }

    final revision = _revision;

    final overrides = await _overrideDao.getAll(
      accountId: accountId,
    );

    _checkCancelled(cancelToken);

    final activeFilters = [
      searchQuery,
      selectedGender,
      selectedRole,
    ].where((value) => value.isNotEmpty).length;

    // Use direct API pagination when possible.
    if (overrides.isEmpty && activeFilters <= 1) {
      return _remoteDataSource.fetchUsers(
        limit: limit,
        skip: skip,
        query: searchQuery,
        gender: selectedGender,
        role: selectedRole,
        sort: sort,
        cancelToken: cancelToken,
      );
    }

    // Collect remote users for merging and filtering.
    final remoteUsers = <UserModel>[];

    int remoteSkip = 0;

    while (true) {
      _checkCancelled(cancelToken);

      final page = await _remoteDataSource.fetchUsers(
        limit: 50,
        skip: remoteSkip,
        query: searchQuery,
        gender:
            searchQuery.isEmpty ? selectedGender : null,
        role: searchQuery.isEmpty &&
                selectedGender.isEmpty
            ? selectedRole
            : null,
        cancelToken: cancelToken,
      );

      remoteUsers.addAll(page.users);

      if (!page.hasMore ||
          page.nextSkip <= remoteSkip) {
        break;
      }

      remoteSkip = page.nextSkip;
    }

    _checkCancelled(cancelToken);

    final overriddenKeys = overrides
        .map((item) => item.recordKey)
        .toSet();

    final merged = <String, UserModel>{};

    // Keep remote users without local overrides.
    for (final user in remoteUsers) {
      if (overriddenKeys.contains(user.recordKey)) {
        continue;
      }

      if (!_matchesGenderAndRole(
        user,
        gender: selectedGender,
        role: selectedRole,
      )) {
        continue;
      }

      merged[user.recordKey] = user;
    }

    // Add local users and edited users.
    for (final item in overrides) {
      final user = item.user;

      if (user == null) {
        continue;
      }

      if (!_matchesFilters(
        user,
        query: searchQuery,
        gender: selectedGender,
        role: selectedRole,
      )) {
        continue;
      }

      merged[user.recordKey] = user;
    }

    final users = merged.values.toList();

    _sortUsers(users, sort);

    _checkCancelled(cancelToken);

    if (revision == _revision) {
      _snapshot = _UsersSnapshot(
        query: searchQuery,
        gender: selectedGender,
        role: selectedRole,
        sort: sort,
        users: users,
      );
    }

    return _paginate(
      users,
      skip: skip,
      limit: limit,
    );
  }

  // Get a user from local storage or API.
  Future<UserModel> getUserByKey(
    String recordKey, {
    CancelToken? cancelToken,
  }) async {
    final override = await _overrideDao.getOverride(
      accountId: accountId,
      recordKey: recordKey,
    );

    _checkCancelled(cancelToken);

    if (override != null) {
      final user = override.user;

      if (user == null) {
        throw const ApiException(
          type: ApiErrorType.notFound,
        );
      }

      return user;
    }

    if (!recordKey.startsWith('remote:')) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    final id = int.tryParse(
      recordKey.substring('remote:'.length),
    );

    if (id == null || id <= 0) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    return _remoteDataSource.fetchUserById(
      id,
      cancelToken: cancelToken,
    );
  }

  // Add a new user.
  Future<UserModel> addUser({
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
  }) async {
    final user = UserModel(
      recordKey: _generateLocalKey(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      email: email.trim(),
      username: username.trim(),
      phone: phone.trim(),
      gender: gender.trim().toLowerCase(),
      age: age,
      image: image.trim(),
      role: role.trim().toLowerCase(),
      address: address,
      companyName: companyName.trim(),
      jobTitle: jobTitle.trim(),
      department: department.trim(),
    );

    _validateUser(user);

    await _remoteDataSource.addUser(user);

    await _overrideDao.saveUser(
      accountId: accountId,
      user: user,
    );

    _invalidateSnapshot();

    return user;
  }

  // Update an existing user.
  Future<UserModel> updateUser(
    UserModel user,
  ) async {
    _validateUser(user);

    if (!user.isLocal) {
      await _remoteDataSource.updateUser(user);
    }

    await _overrideDao.saveUser(
      accountId: accountId,
      user: user,
    );

    _invalidateSnapshot();

    return user;
  }

  // Delete a user.
  Future<void> deleteUser(
    UserModel user,
  ) async {
    final remoteId = user.remoteId;

    if (remoteId != null) {
      await _remoteDataSource.deleteUser(remoteId);
    }

    await _overrideDao.markDeleted(
      accountId: accountId,
      recordKey: user.recordKey,
      remoteId: remoteId,
    );

    _invalidateSnapshot();
  }

  // Filter by gender and role.
  bool _matchesGenderAndRole(
    UserModel user, {
    required String gender,
    required String role,
  }) {
    if (gender.isNotEmpty &&
        user.gender.toLowerCase() != gender) {
      return false;
    }

    if (role.isNotEmpty &&
        user.role.toLowerCase() != role) {
      return false;
    }

    return true;
  }

  // Search and filter local user records.
  bool _matchesFilters(
    UserModel user, {
    required String query,
    required String gender,
    required String role,
  }) {
    if (!_matchesGenderAndRole(
      user,
      gender: gender,
      role: role,
    )) {
      return false;
    }

    if (query.isEmpty) {
      return true;
    }

    final search = query.toLowerCase();

    return [
      user.fullName,
      user.username,
      user.email,
      user.phone,
    ].any((value) {
      return value.toLowerCase().contains(search);
    });
  }

  // Apply sorting to merged users.
  void _sortUsers(
    List<UserModel> users,
    UserSort sort,
  ) {
    users.sort((a, b) {
      int result;

      switch (sort) {
        case UserSort.none:
          result = 0;
          break;

        case UserSort.nameAsc:
          result = a.firstName
              .toLowerCase()
              .compareTo(b.firstName.toLowerCase());
          break;

        case UserSort.nameDesc:
          result = b.firstName
              .toLowerCase()
              .compareTo(a.firstName.toLowerCase());
          break;

        case UserSort.ageAsc:
          result = _compareAge(a, b);
          break;

        case UserSort.ageDesc:
          result = _compareAge(
            a,
            b,
            descending: true,
          );
          break;
      }

      if (result != 0) {
        return result;
      }

      final aId = a.remoteId;
      final bId = b.remoteId;

      if (aId != null && bId != null) {
        return aId.compareTo(bId);
      }

      if (aId != null) return -1;

      if (bId != null) return 1;

      return a.recordKey.compareTo(b.recordKey);
    });
  }

  // Users without age are always placed last.
  int _compareAge(
    UserModel a,
    UserModel b, {
    bool descending = false,
  }) {
    final aAge = a.age;
    final bAge = b.age;

    if (aAge == null && bAge == null) return 0;

    if (aAge == null) return 1;

    if (bAge == null) return -1;

    return descending
        ? bAge.compareTo(aAge)
        : aAge.compareTo(bAge);
  }

  // Apply pagination to merged users.
  UsersPage _paginate(
    List<UserModel> users, {
    required int skip,
    required int limit,
  }) {
    final start = min(skip, users.length);

    final end = limit == 0
        ? users.length
        : min(start + limit, users.length);

    return UsersPage(
      users: users.sublist(start, end),
      total: users.length,
      skip: skip,
      limit: limit,
    );
  }

  // Validate user data.
  void _validateUser(UserModel user) {
    final validEmail = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    ).hasMatch(user.email.trim());

    if (user.firstName.trim().isEmpty ||
        user.lastName.trim().isEmpty ||
        !validEmail ||
        (user.age != null && user.age! < 0) ||
        !['admin', 'moderator', 'user'].contains(user.role) ||
        !['', 'male', 'female'].contains(user.gender)) {
      throw const ApiException(
        type: ApiErrorType.validation,
      );
    }
  }

  // Generate a unique local identity.
  String _generateLocalKey() {
    final random = Random.secure();

    final id = List.generate(
      16,
      (_) => random.nextInt(256)
          .toRadixString(16)
          .padLeft(2, '0'),
    ).join();

    return 'local:$id';
  }

  void _checkCancelled(CancelToken? cancelToken) {
    if (cancelToken?.isCancelled ?? false) {
      throw const ApiException(
        type: ApiErrorType.cancelled,
      );
    }
  }

  void _invalidateSnapshot() {
    _snapshot = null;
    _revision++;
  }
}

class _UsersSnapshot {
  final String query;
  final String gender;
  final String role;
  final UserSort sort;
  final List<UserModel> users;

  _UsersSnapshot({
    required this.query,
    required this.gender,
    required this.role,
    required this.sort,
    required List<UserModel> users,
  }) : users = List.unmodifiable(users);
}