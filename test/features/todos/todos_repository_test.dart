import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/todos/data/dao/todo_override_dao.dart';
import 'package:store/features/todos/data/datasources/todos_remote_datasource.dart';
import 'package:store/features/todos/data/models/todo_model.dart';
import 'package:store/features/todos/data/repositories/todos_repository.dart';

import 'package:store/features/users/data/models/user_model.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';

class MockTodosRemoteDataSource extends Mock
    implements TodosRemoteDataSource {}

class MockUsersRepository extends Mock
    implements UsersRepository {}

void main() {
  late AppDatabase database;
  late TodoOverrideDao dao;
  late MockTodosRemoteDataSource remote;
  late MockUsersRepository usersRepository;
  late TodosRepository repository;

  const accountId = 1;

  const user = UserModel(
    recordKey: 'remote:1',
    remoteId: 1,
    firstName: 'Ahmed',
    lastName: 'Ali',
    email: 'ahmed@example.com',
  );

  const secondUser = UserModel(
    recordKey: 'remote:2',
    remoteId: 2,
    firstName: 'Mohammed',
    lastName: 'Ali',
    email: 'mohammed@example.com',
  );

  final remoteTodo = TodoModel(
    recordKey: 'remote:1',
    remoteId: 1,
    userKey: user.recordKey,
    title: 'Check inventory',
    completed: false,
  );

  final secondTodo = TodoModel(
    recordKey: 'remote:2',
    remoteId: 2,
    userKey: user.recordKey,
    title: 'Review invoices',
    completed: true,
  );

  final localTodo = TodoModel(
    recordKey: 'local:task1',
    remoteId: null,
    userKey: user.recordKey,
    title: 'Arrange products',
    completed: false,
  );

  Matcher apiError(ApiErrorType type) {
    return isA<ApiException>().having(
      (error) => error.type,
      'type',
      type,
    );
  }

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );

    await database.initialize();

    dao = TodoOverrideDao(database);

    remote = MockTodosRemoteDataSource();

    usersRepository = MockUsersRepository();

    when(
      () => usersRepository.accountId,
    ).thenReturn(accountId);

    repository = TodosRepository(
      remote,
      dao,
      usersRepository,
      accountId: accountId,
    );
  });

  tearDown(() async {
    await database.close();
  });

  group('TodosRepository - Loading todos', () {
    // 1. Invalid account configuration.

    test('rejects invalid repository account', () {
      expect(
        () => TodosRepository(
          remote,
          dao,
          usersRepository,
          accountId: 0,
        ),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () => TodosRepository(
          remote,
          dao,
          usersRepository,
          accountId: 2,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    // 2. Load remote todos without duplicates.

    test('loads remote todos and removes duplicates', () async {
      when(
        () => remote.fetchTodos(),
      ).thenAnswer(
        (_) async => [
          remoteTodo,
          secondTodo,
          remoteTodo,
        ],
      );

      final result = await repository.fetchTodos();

      expect(
        result.items,
        [remoteTodo, secondTodo],
      );

      expect(result.remoteError, isNull);
      expect(result.isPartial, isFalse);
    });

    // 3. Merge local overrides.

    test('merges local changes and excludes deleted todos', () async {
      final updated = remoteTodo.copyWith(
        title: 'Updated inventory task',
        completed: true,
      );

      await dao.saveTodo(
        accountId: accountId,
        todo: updated,
      );

      await dao.saveTodo(
        accountId: accountId,
        todo: localTodo,
      );

      await dao.deleteTodo(
        accountId: accountId,
        todo: secondTodo,
      );

      when(
        () => remote.fetchTodos(),
      ).thenAnswer(
        (_) async => [remoteTodo, secondTodo],
      );

      final result = await repository.fetchTodos();

      expect(
        result.items,
        unorderedEquals([updated, localTodo]),
      );

      expect(result.isPartial, isFalse);
    });

    // 4-6. Offline fallback cases.

    for (final errorType in [
      ApiErrorType.connection,
      ApiErrorType.timeout,
      ApiErrorType.server,
    ]) {
      test(
        'returns local todos when ${errorType.name} occurs',
        () async {
          await dao.saveTodo(
            accountId: accountId,
            todo: localTodo,
          );

          when(
            () => remote.fetchTodos(),
          ).thenThrow(
            ApiException(type: errorType),
          );

          final result = await repository.fetchTodos();

          expect(result.items, [localTodo]);
          expect(result.remoteError, errorType);
          expect(result.isPartial, isTrue);
        },
      );
    }

    // 7. Unauthorized error must propagate.

    test('propagates unauthorized errors', () async {
      when(
        () => remote.fetchTodos(),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.unauthorized,
        ),
      );

      await expectLater(
        repository.fetchTodos(),
        throwsA(
          apiError(ApiErrorType.unauthorized),
        ),
      );
    });

    // 8. Account isolation.

    test('isolates local todos between accounts', () async {
      await dao.saveTodo(
        accountId: 2,
        todo: localTodo,
      );

      when(
        () => remote.fetchTodos(),
      ).thenAnswer(
        (_) async => [remoteTodo],
      );

      final result = await repository.fetchTodos();

      expect(result.items, [remoteTodo]);

      await expectLater(
        repository.getTodoByKey(
          localTodo.recordKey,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );

      expect(
        await dao.getAll(accountId: 2),
        hasLength(1),
      );
    });
  });

  group('TodosRepository - Todo details', () {
    // 9. Read local todo.

    test('returns local todo without API request', () async {
      await dao.saveTodo(
        accountId: accountId,
        todo: localTodo,
      );

      final result = await repository.getTodoByKey(
        localTodo.recordKey,
      );

      expect(result, localTodo);

      verifyZeroInteractions(remote);
    });

    // 10. Read remote todo.

    test('fetches remote todo when no local override exists', () async {
      when(
        () => remote.fetchTodoById(1),
      ).thenAnswer(
        (_) async => remoteTodo,
      );

      final result = await repository.getTodoByKey(
        'remote:1',
      );

      expect(result, remoteTodo);

      verify(
        () => remote.fetchTodoById(1),
      ).called(1);
    });

    // 11. Invalid todo keys.

    test('rejects invalid todo record keys', () async {
      for (final key in [
        '',
        'invalid',
        'remote:0',
        'remote:01',
        'remote:abc',
        'local:',
        'local:invalid key',
      ]) {
        await expectLater(
          repository.getTodoByKey(key),
          throwsA(
            apiError(ApiErrorType.validation),
          ),
        );
      }

      verifyZeroInteractions(remote);
    });

    // 12. Missing local todo.

    test('returns notFound for missing local todo', () async {
      await expectLater(
        repository.getTodoByKey('local:missing'),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );

      verifyZeroInteractions(remote);
    });

    // 13. Deleted remote todo.

    test('rejects deleted remote todo', () async {
      await dao.deleteTodo(
        accountId: accountId,
        todo: remoteTodo,
      );

      await expectLater(
        repository.getTodoByKey(
          remoteTodo.recordKey,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );

      verifyZeroInteractions(remote);
    });
  });

  group('TodosRepository - Assign and create todos', () {
    // 14. Retrieve assigned user.

    test('returns matching assigned user', () async {
      when(
        () => usersRepository.getUserByKey(
          user.recordKey,
        ),
      ).thenAnswer((_) async => user);

      final result = await repository.getUserByKey(
        user.recordKey,
      );

      expect(result, user);
    });

    // 15. Mismatched assigned user.

    test('rejects mismatched user identity', () async {
      when(
        () => usersRepository.getUserByKey(
          user.recordKey,
        ),
      ).thenAnswer((_) async => secondUser);

      await expectLater(
        repository.getUserByKey(
          user.recordKey,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );
    });

    // 16. Create local todo.

    test('creates and stores a new local todo', () async {
      when(
        () => usersRepository.getUserByKey(
          user.recordKey,
        ),
      ).thenAnswer((_) async => user);

      final result = await repository.createTodo(
        title: '  Prepare invoice  ',
        userKey: user.recordKey,
      );

      expect(result.title, 'Prepare invoice');
      expect(result.isLocalOnly, isTrue);
      expect(result.isPending, isTrue);
      expect(result.userKey, user.recordKey);

      expect(
        result.recordKey,
        matches(r'^local:[a-f0-9]{32}$'),
      );

      final stored = await dao.getByKey(
        accountId: accountId,
        recordKey: result.recordKey,
      );

      expect(stored?.todo, result);

      verifyZeroInteractions(remote);
    });

    // 17. Empty title.

    test('rejects empty todo title', () async {
      await expectLater(
        repository.createTodo(
          title: '   ',
          userKey: user.recordKey,
        ),
        throwsA(
          apiError(ApiErrorType.validation),
        ),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );

      verifyNever(
        () => usersRepository.getUserByKey(
          user.recordKey,
        ),
      );
    });

    // 18. Invalid assigned user key.

    test('rejects invalid assigned user key', () async {
      await expectLater(
        repository.createTodo(
          title: 'New task',
          userKey: 'invalid',
        ),
        throwsA(
          apiError(ApiErrorType.validation),
        ),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });

    // 19. Assigned user not found.

    test('does not create todo for missing user', () async {
      when(
        () => usersRepository.getUserByKey(
          user.recordKey,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.notFound,
        ),
      );

      await expectLater(
        repository.createTodo(
          title: 'New task',
          userKey: user.recordKey,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });
  });

  group('TodosRepository - Update and delete', () {
    // 20. Update todo without changing assigned user.

    test('updates todo locally without revalidating same user', () async {
      final updated = await repository.updateTodo(
        original: remoteTodo,
        title: '  Updated task  ',
        userKey: remoteTodo.userKey,
        completed: true,
      );

      expect(updated.recordKey, remoteTodo.recordKey);
      expect(updated.remoteId, remoteTodo.remoteId);
      expect(updated.title, 'Updated task');
      expect(updated.completed, isTrue);

      final stored = await dao.getByKey(
        accountId: accountId,
        recordKey: remoteTodo.recordKey,
      );

      expect(stored?.todo, updated);

      verifyNever(
        () => usersRepository.getUserByKey(
          user.recordKey,
        ),
      );

      verifyZeroInteractions(remote);
    });

    // 21. Reassign todo.

    test('validates new user before reassigning task', () async {
      when(
        () => usersRepository.getUserByKey(
          secondUser.recordKey,
        ),
      ).thenAnswer((_) async => secondUser);

      final result = await repository.updateTodo(
        original: remoteTodo,
        title: remoteTodo.title,
        userKey: secondUser.recordKey,
        completed: false,
      );

      expect(
        result.userKey,
        secondUser.recordKey,
      );

      final stored = await dao.getByKey(
        accountId: accountId,
        recordKey: remoteTodo.recordKey,
      );

      expect(stored?.todo, result);

      verify(
        () => usersRepository.getUserByKey(
          secondUser.recordKey,
        ),
      ).called(1);
    });

    // 22. Reassignment failure.

    test('preserves original todo when reassignment fails', () async {
      await dao.saveTodo(
        accountId: accountId,
        todo: remoteTodo,
      );

      when(
        () => usersRepository.getUserByKey(
          secondUser.recordKey,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.notFound,
        ),
      );

      await expectLater(
        repository.updateTodo(
          original: remoteTodo,
          title: 'Updated title',
          userKey: secondUser.recordKey,
          completed: true,
        ),
        throwsA(
          apiError(ApiErrorType.notFound),
        ),
      );

      final stored = await dao.getByKey(
        accountId: accountId,
        recordKey: remoteTodo.recordKey,
      );

      expect(stored?.todo, remoteTodo);
    });

    // 23. Preserve latest changes when completing todo.

    test('completion preserves latest local todo data', () async {
      final latest = remoteTodo.copyWith(
        title: 'Latest saved title',
        userKey: secondUser.recordKey,
      );

      await dao.saveTodo(
        accountId: accountId,
        todo: latest,
      );

      final result = await repository.setCompleted(
        todo: remoteTodo,
        completed: true,
      );

      expect(result.title, latest.title);

      expect(
        result.userKey,
        secondUser.recordKey,
      );

      expect(result.completed, isTrue);

      final stored = await dao.getByKey(
        accountId: accountId,
        recordKey: remoteTodo.recordKey,
      );

      expect(stored?.todo, result);
    });

    // 24. Ignore unchanged completion status.

    test('does not create override for unchanged status', () async {
      final result = await repository.setCompleted(
        todo: remoteTodo,
        completed: false,
      );

      expect(result, remoteTodo);

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });

    // 25. Delete local todo permanently.

    test('permanently removes local todo', () async {
      await dao.saveTodo(
        accountId: accountId,
        todo: localTodo,
      );

      await repository.deleteTodo(localTodo);

      final stored = await dao.getByKey(
        accountId: accountId,
        recordKey: localTodo.recordKey,
      );

      expect(stored, isNull);

      verifyZeroInteractions(remote);
    });

    // 26. Delete remote todo locally.

    test('stores deletion marker for remote todo', () async {
      await repository.deleteTodo(remoteTodo);

      final stored = await dao.getByKey(
        accountId: accountId,
        recordKey: remoteTodo.recordKey,
      );

      expect(stored, isNotNull);
      expect(stored?.isDeleted, isTrue);
      expect(stored?.todo, isNull);
      expect(stored?.remoteId, remoteTodo.remoteId);

      when(
        () => remote.fetchTodos(),
      ).thenAnswer(
        (_) async => [remoteTodo, secondTodo],
      );

      final result = await repository.fetchTodos();

      expect(result.items, [secondTodo]);
    });
  });

  group('TodosRepository - Cancellation', () {
    // 27. Cancellation before loading.

    test('rejects request cancelled before loading', () async {
      final cancelToken = CancelToken();

      cancelToken.cancel('Test cancellation');

      await expectLater(
        repository.fetchTodos(
          cancelToken: cancelToken,
        ),
        throwsA(
          apiError(ApiErrorType.cancelled),
        ),
      );

      verifyZeroInteractions(remote);
    });

    // 28. Cancellation during creation.

    test('does not save todo cancelled during user validation', () async {
      final cancelToken = CancelToken();

      final completer = Completer<UserModel>();

      when(
        () => usersRepository.getUserByKey(
          user.recordKey,
          cancelToken: cancelToken,
        ),
      ).thenAnswer(
        (_) => completer.future,
      );

      final request = repository.createTodo(
        title: 'Cancelled task',
        userKey: user.recordKey,
        cancelToken: cancelToken,
      );

      final expectation = expectLater(
        request,
        throwsA(
          apiError(ApiErrorType.cancelled),
        ),
      );

      cancelToken.cancel();

      completer.complete(user);

      await expectation;

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });

    // 29. Propagate remote cancellation.

    test('does not treat cancellation as partial loading failure', () async {
      when(
        () => remote.fetchTodos(),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.cancelled,
        ),
      );

      await expectLater(
        repository.fetchTodos(),
        throwsA(
          apiError(ApiErrorType.cancelled),
        ),
      );
    });
  });
}