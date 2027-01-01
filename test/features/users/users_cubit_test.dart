import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/users/data/datasources/users_remote_datasource.dart';
import 'package:store/features/users/data/models/address_model.dart';
import 'package:store/features/users/data/models/user_model.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';
import 'package:store/features/users/presentation/cubit/users_cubit.dart';
import 'package:store/features/users/presentation/cubit/users_state.dart';

class MockUsersRepository extends Mock implements UsersRepository {}

void main() {
  const user1 = UserModel(
    recordKey: 'remote:1',
    remoteId: 1,
    firstName: 'Ahmed',
    lastName: 'Ali',
    email: 'ahmed@example.com',
    gender: 'male',
    role: 'user',
  );

  const user2 = UserModel(
    recordKey: 'remote:2',
    remoteId: 2,
    firstName: 'Sara',
    lastName: 'Ali',
    email: 'sara@example.com',
    gender: 'female',
    role: 'admin',
  );

  const user3 = UserModel(
    recordKey: 'remote:3',
    remoteId: 3,
    firstName: 'Omar',
    lastName: 'Hassan',
    email: 'omar@example.com',
  );

  const localUser = UserModel(
    recordKey: 'local:abc',
    firstName: 'New',
    lastName: 'Customer',
    email: 'new@example.com',
  );

  final updatedUser = user1.copyWith(firstName: 'Updated');

  UsersPage page(
    List<UserModel> users, {
    int skip = 0,
    int total = 4,
  }) {
    return UsersPage(
      users: users,
      total: total,
      skip: skip,
      limit: 20,
    );
  }

  final firstPage = page([user1, user2]);
  final nextPage = page([updatedUser, user3], skip: 2);

  late MockUsersRepository repository;
  late UsersCubit cubit;
  late UserDetailsCubit details;

  setUpAll(() {
    registerFallbackValue(CancelToken());
    registerFallbackValue(UserSort.none);
  });

  void stubList(Future<UsersPage> Function(Invocation) operation) {
    when(
      () => repository.fetchUsers(
        limit: 20,
        skip: any(named: 'skip'),
        query: any(named: 'query'),
        gender: any(named: 'gender'),
        role: any(named: 'role'),
        sort: any(named: 'sort'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(operation);
  }

  void verifyList({
    int skip = 0,
    String query = '',
    String gender = '',
    String role = '',
    UserSort sort = UserSort.none,
    int count = 1,
  }) {
    verify(
      () => repository.fetchUsers(
        limit: 20,
        skip: skip,
        query: query,
        gender: gender,
        role: role,
        sort: sort,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).called(count);
  }

  void verifyNoList() {
    verifyNever(
      () => repository.fetchUsers(
        limit: 20,
        skip: any(named: 'skip'),
        query: any(named: 'query'),
        gender: any(named: 'gender'),
        role: any(named: 'role'),
        sort: any(named: 'sort'),
        cancelToken: any(named: 'cancelToken'),
      ),
    );
  }

  setUp(() {
    repository = MockUsersRepository();

    stubList((_) async => firstPage);

    when(
      () => repository.getUserByKey(
        user1.recordKey,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => user1);

    when(
      () => repository.getUserByKey(
        user2.recordKey,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => user2);

    cubit = UsersCubit(repository);
    details = UserDetailsCubit(repository);
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }

    if (!details.isClosed) {
      await details.close();
    }
  });

  group('UsersCubit - Loading and refresh', () {
    test('initializes with loading and success states', () async {
      expect(cubit.state, UsersState());

      final emissions = expectLater(
        cubit.stream.map((state) => state.status),
        emitsInOrder([UsersStatus.loading, UsersStatus.success]),
      );

      await cubit.initialize();
      await emissions;

      expect(cubit.state.users, [user1, user2]);
      expect(cubit.state.total, 4);
      expect(cubit.state.nextSkip, 2);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.errorType, isNull);

      verifyList();
    });

    test('maps load failure and succeeds on retry', () async {
      stubList((_) async {
        throw const ApiException(type: ApiErrorType.connection);
      });

      await cubit.loadUsers();

      expect(cubit.state.status, UsersStatus.failure);
      expect(cubit.state.errorType, ApiErrorType.connection);
      expect(cubit.state.users, isEmpty);

      stubList((_) async => firstPage);
      await cubit.loadUsers();

      expect(cubit.state.status, UsersStatus.success);
      expect(cubit.state.errorType, isNull);
      expect(cubit.state.users, [user1, user2]);
    });

    test('keeps existing users during refresh and on refresh failure',
        () async {
      await cubit.initialize();

      final pending = Completer<UsersPage>();
      stubList((_) => pending.future);

      final request = cubit.refresh();

      expect(cubit.state.status, UsersStatus.success);
      expect(cubit.state.isRefreshing, isTrue);
      expect(cubit.state.users, [user1, user2]);

      pending.completeError(
        const ApiException(type: ApiErrorType.timeout),
      );

      await request;

      expect(cubit.state.status, UsersStatus.success);
      expect(cubit.state.users, [user1, user2]);
      expect(cubit.state.errorType, ApiErrorType.timeout);
      expect(cubit.state.isRefreshing, isFalse);

      stubList((_) async => page([user3], total: 1));
      await cubit.refresh();

      expect(cubit.state.users, [user3]);
      expect(cubit.state.errorType, isNull);
    });

    test('cancels outdated list request and ignores late result', () async {
      final pending = Completer<UsersPage>();
      late CancelToken oldToken;

      stubList((invocation) {
        oldToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final oldRequest = cubit.loadUsers();

      stubList((_) async => page([user2], total: 1));

      await cubit.setGender('female');

      expect(oldToken.isCancelled, isTrue);

      pending.complete(firstPage);
      await oldRequest;

      expect(cubit.state.gender, 'female');
      expect(cubit.state.users, [user2]);
      expect(cubit.state.status, UsersStatus.success);
    });
  });

  group('UsersCubit - Search and filters', () {
    test('trims search and debounces rapid changes', () async {
      final completed = cubit.stream.firstWhere(
        (state) =>
            state.status == UsersStatus.success &&
            state.query == 'Ahmed',
      );

      cubit.onSearchChanged('A');
      cubit.onSearchChanged('Ah');
      cubit.onSearchChanged('  Ahmed  ');
      cubit.onSearchChanged('Ahmed');

      expect(cubit.state.query, 'Ahmed');
      expect(cubit.state.status, UsersStatus.loading);
      expect(cubit.state.users, isEmpty);

      verifyNoList();

      await completed.timeout(const Duration(seconds: 5));

      expect(cubit.state.users, [user1, user2]);
      verifyList(query: 'Ahmed');
      verifyNoMoreInteractions(repository);
    });

    test('normalizes filters, preserves combined filters and clears all',
        () async {
      cubit.onSearchChanged('Ahmed');

      await cubit.setGender(' MALE ');
      verifyList(query: 'Ahmed', gender: 'male');

      await cubit.setRole(' ADMIN ');
      verifyList(query: 'Ahmed', gender: 'male', role: 'admin');

      await cubit.setSort(UserSort.nameDesc);
      verifyList(
        query: 'Ahmed',
        gender: 'male',
        role: 'admin',
        sort: UserSort.nameDesc,
      );

      expect(cubit.state.role, 'admin');
      expect(cubit.state.sort, UserSort.nameDesc);

      await cubit.clearFilters();

      expect(cubit.state.query, '');
      expect(cubit.state.gender, '');
      expect(cubit.state.role, '');
      expect(cubit.state.sort, UserSort.none);

      verifyList();
      verifyNoMoreInteractions(repository);
    });

    test('ignores unchanged query, gender, role and sorting', () async {
      await cubit.initialize();
      verifyList();

      final previous = cubit.state;

      cubit.onSearchChanged('  ');
      await cubit.setGender(null);
      await cubit.setRole(null);
      await cubit.setSort(UserSort.none);

      expect(cubit.state, same(previous));
      verifyNoMoreInteractions(repository);
    });

    test('search cancels pending old response before debounce fires',
        () async {
      final pending = Completer<UsersPage>();
      late CancelToken token;

      stubList((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.loadUsers();

      cubit.onSearchChanged('Sara');

      expect(token.isCancelled, isTrue);

      pending.complete(firstPage);
      await request;

      expect(cubit.state.query, 'Sara');
      expect(cubit.state.status, UsersStatus.loading);
      expect(cubit.state.users, isEmpty);

      // Explicit load cancels the pending debounce.
      stubList((_) async => page([user2], total: 1));

      await cubit.loadUsers();

      expect(cubit.state.users, [user2]);
      verifyList(query: 'Sara');
    });
  });

  group('UsersCubit - Pagination and disposal', () {
    test('merges next page without duplicate record keys', () async {
      await cubit.initialize();

      stubList((_) async => nextPage);
      await cubit.loadMore();

      expect(cubit.state.users, [updatedUser, user2, user3]);
      expect(cubit.state.nextSkip, 4);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isLoadingMore, isFalse);

      verifyList();
      verifyList(skip: 2);
    });

    test('preserves users and offset when loading more fails then retries',
        () async {
      await cubit.initialize();

      stubList((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.loadMore();

      expect(cubit.state.users, [user1, user2]);
      expect(cubit.state.status, UsersStatus.success);
      expect(cubit.state.nextSkip, 2);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.loadMoreErrorType, ApiErrorType.timeout);
      expect(cubit.state.isLoadingMore, isFalse);

      stubList((_) async => nextPage);
      await cubit.loadMore();

      expect(cubit.state.users, [updatedUser, user2, user3]);
      expect(cubit.state.loadMoreErrorType, isNull);
    });

    test('blocks pagination before load, during request and after last page',
        () async {
      await cubit.loadMore();
      verifyNoList();

      await cubit.initialize();
      verifyList();

      final pending = Completer<UsersPage>();
      stubList((_) => pending.future);

      final request = cubit.loadMore();

      expect(cubit.state.isLoadingMore, isTrue);

      await cubit.loadMore();

      pending.complete(nextPage);
      await request;

      await cubit.loadMore();

      verifyList(skip: 2);
      verifyNoMoreInteractions(repository);
    });

    test('stops pagination when returned offset does not advance', () async {
      await cubit.initialize();
      stubList((_) async => firstPage);

      await cubit.loadMore();

      expect(cubit.state.users, [user1, user2]);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isLoadingMore, isFalse);
    });

    test('closing cancels active list request and ignores late error',
        () async {
      final pending = Completer<UsersPage>();
      late CancelToken token;

      stubList((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.loadUsers();
      await cubit.close();

      expect(token.isCancelled, isTrue);

      pending.completeError(
        const ApiException(type: ApiErrorType.connection),
      );
      await request;

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.status, UsersStatus.loading);
    });

    test('closing cancels pending search debounce', () async {
      cubit.onSearchChanged('Ahmed');

      await cubit.close();
      await Future<void>.delayed(const Duration(milliseconds: 450));

      verifyNoList();
      expect(cubit.isClosed, isTrue);
    });
  });

  group('UserDetailsCubit - Loading and user operations', () {
    test('supports initial user without network lookup', () async {
      final initialized = UserDetailsCubit(repository, initialUser: user1);
      addTearDown(initialized.close);

      expect(details.state, const UserDetailsState());
      expect(initialized.state.status, UserDetailsStatus.success);
      expect(initialized.state.user, user1);

      verifyZeroInteractions(repository);
    });

    test('loads user details and exposes successful result', () async {
      final emissions = expectLater(
        details.stream.map((state) => state.status),
        emitsInOrder([
          UserDetailsStatus.loading,
          UserDetailsStatus.success,
        ]),
      );

      await details.loadUser(user1.recordKey);
      await emissions;

      expect(details.state.user, user1);
      expect(details.state.errorType, isNull);
    });

    test('maps details failure and retries same record key', () async {
      when(
        () => repository.getUserByKey(
          user1.recordKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.notFound);
      });

      await details.loadUser(user1.recordKey);

      expect(details.state.status, UserDetailsStatus.failure);
      expect(details.state.errorType, ApiErrorType.notFound);

      when(
        () => repository.getUserByKey(
          user1.recordKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => user1);

      await details.retry();

      expect(details.state.status, UserDetailsStatus.success);
      expect(details.state.user, user1);
      expect(details.state.errorType, isNull);
    });

    test('cancels old details request when another user is selected',
        () async {
      final pending = Completer<UserModel>();
      late CancelToken token;

      when(
        () => repository.getUserByKey(
          user1.recordKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final first = details.loadUser(user1.recordKey);

      await details.loadUser(user2.recordKey);

      expect(token.isCancelled, isTrue);

      pending.complete(user1);
      await first;

      expect(details.state.user, user2);
    });

    test('adds new user and stores returned model', () async {
      when(
        () => repository.addUser(
          firstName: 'New',
          lastName: 'Customer',
          email: 'new@example.com',
          username: '',
          phone: '',
          gender: '',
          age: null,
          image: '',
          role: 'user',
          address: const AddressModel(),
          companyName: '',
          jobTitle: '',
          department: '',
        ),
      ).thenAnswer((_) async => localUser);

      final result = await details.addUser(
        firstName: 'New',
        lastName: 'Customer',
        email: 'new@example.com',
      );

      expect(result, isTrue);
      expect(details.state.action, UserAction.add);
      expect(details.state.actionStatus, UserActionStatus.success);
      expect(details.state.status, UserDetailsStatus.success);
      expect(details.state.user, localUser);
      expect(details.state.actionErrorType, isNull);
    });

    test('updates currently selected user', () async {
      await details.loadUser(user1.recordKey);

      when(() => repository.updateUser(updatedUser))
          .thenAnswer((_) async => updatedUser);

      expect(await details.updateUser(updatedUser), isTrue);

      expect(details.state.user, updatedUser);
      expect(details.state.action, UserAction.update);
      expect(details.state.actionStatus, UserActionStatus.success);

      verify(() => repository.updateUser(updatedUser)).called(1);
    });

    test('rejects update or deletion without matching selected user',
        () async {
      expect(await details.updateUser(user1), isFalse);
      expect(await details.deleteUser(), isFalse);

      await details.loadUser(user1.recordKey);

      expect(await details.updateUser(user2), isFalse);

      verifyNever(() => repository.updateUser(user1));
      verifyNever(() => repository.updateUser(user2));
      verifyNever(() => repository.deleteUser(user1));
    });

    test('deletes selected user and clears saved record key', () async {
      await details.loadUser(user1.recordKey);

      when(() => repository.deleteUser(user1)).thenAnswer((_) async {});

      expect(await details.deleteUser(), isTrue);

      expect(details.state.status, UserDetailsStatus.deleted);
      expect(details.state.user, isNull);
      expect(details.state.action, UserAction.delete);
      expect(details.state.actionStatus, UserActionStatus.success);

      await details.retry();

      verify(
        () => repository.getUserByKey(
          user1.recordKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);

      verify(() => repository.deleteUser(user1)).called(1);
    });

    test('preserves selected user after failed update and resets action',
        () async {
      await details.loadUser(user1.recordKey);

      when(() => repository.updateUser(updatedUser))
          .thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.validation);
      });

      expect(await details.updateUser(updatedUser), isFalse);

      expect(details.state.user, user1);
      expect(details.state.actionStatus, UserActionStatus.failure);
      expect(details.state.actionErrorType, ApiErrorType.validation);

      details.resetAction();

      expect(details.state.action, UserAction.none);
      expect(details.state.actionStatus, UserActionStatus.idle);
      expect(details.state.actionErrorType, isNull);
      expect(details.state.user, user1);
    });

    test('blocks concurrent user actions and detail loads while saving',
        () async {
      await details.loadUser(user1.recordKey);

      final pending = Completer<UserModel>();

      when(() => repository.updateUser(updatedUser))
          .thenAnswer((_) => pending.future);

      final request = details.updateUser(updatedUser);

      expect(details.state.isSaving, isTrue);
      expect(details.state.isBusy, isTrue);

      expect(await details.updateUser(updatedUser), isFalse);
      expect(await details.deleteUser(), isFalse);

      await details.loadUser(user2.recordKey);
      details.resetAction();

      expect(details.state.isSaving, isTrue);
      expect(details.state.user, user1);

      pending.complete(updatedUser);

      expect(await request, isTrue);
      expect(details.state.user, updatedUser);

      verify(() => repository.updateUser(updatedUser)).called(1);
      verifyNever(() => repository.deleteUser(user1));
      verifyNever(
        () => repository.getUserByKey(
          user2.recordKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      );
    });

    test('ignores late successful mutation after closing details cubit',
        () async {
      await details.loadUser(user1.recordKey);

      final pending = Completer<UserModel>();

      when(() => repository.updateUser(updatedUser))
          .thenAnswer((_) => pending.future);

      final request = details.updateUser(updatedUser);

      await details.close();
      pending.complete(updatedUser);

      expect(await request, isTrue);
      expect(details.isClosed, isTrue);
      expect(details.state.user, user1);
    });
  });
}
