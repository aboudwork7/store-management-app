import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/todos/data/models/todo_model.dart';
import 'package:store/features/todos/data/repositories/todos_repository.dart';
import 'package:store/features/todos/presentation/cubit/todos_cubit.dart';
import 'package:store/features/todos/presentation/cubit/todos_state.dart';

class MockTodosRepository extends Mock implements TodosRepository {}

void main() {
  const userKey = 'remote:5';
  const secondUserKey = 'remote:6';

  final first = TodoModel(
    recordKey: 'remote:1',
    remoteId: 1,
    userKey: userKey,
    title: 'Check inventory',
    completed: false,
  );

  final second = TodoModel(
    recordKey: 'remote:2',
    remoteId: 2,
    userKey: userKey,
    title: 'Send invoice',
    completed: true,
  );

  final third = TodoModel(
    recordKey: 'remote:3',
    remoteId: 3,
    userKey: secondUserKey,
    title: 'Check prices',
    completed: false,
  );

  final created = TodoModel(
    recordKey: 'local:new_todo',
    remoteId: null,
    userKey: userKey,
    title: 'New task',
    completed: false,
  );

  final updated = first.copyWith(title: 'Updated task');
  final completed = first.copyWith(completed: true);
  final todos = [first, second, third];

  late MockTodosRepository repository;
  late TodosCubit cubit;

  setUpAll(() {
    registerFallbackValue(CancelToken());
  });

  void stubLoad(Future<TodosLoadResult> Function(Invocation) operation) {
    when(
      () => repository.fetchTodos(
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(operation);
  }

  void stubCreate(Future<TodoModel> Function(Invocation) operation) {
    when(
      () => repository.createTodo(
        title: 'New task',
        userKey: userKey,
        completed: false,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(operation);
  }

  Future<TodoModel?> createTodo() {
    return cubit.createTodo(title: 'New task', userKey: userKey);
  }

  setUp(() {
    repository = MockTodosRepository();

    stubLoad((_) async => TodosLoadResult(items: todos));

    stubCreate((_) async => created);

    when(
      () => repository.updateTodo(
        original: first,
        title: 'Updated task',
        userKey: userKey,
        completed: false,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => updated);

    when(
      () => repository.setCompleted(todo: first, completed: true),
    ).thenAnswer((_) async => completed);

    when(() => repository.deleteTodo(first)).thenAnswer((_) async {});

    cubit = TodosCubit(repository);
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  group('TodosCubit - Loading and refresh', () {
    test('initializes with loading and successful states', () async {
      expect(cubit.state, TodosState());
      expect(cubit.state.isInitial, isTrue);

      final emissions = expectLater(
        cubit.stream.map((state) => state.status),
        emitsInOrder([TodosStatus.loading, TodosStatus.success]),
      );

      await cubit.initialize();
      await emissions;

      expect(cubit.state.todos, todos);
      expect(cubit.state.isSuccess, isTrue);
      expect(cubit.state.isPartial, isFalse);
      expect(cubit.state.errorType, isNull);

      verify(
        () => repository.fetchTodos(
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('loads partial data and clears remote error after successful retry',
        () async {
      stubLoad((_) async => TodosLoadResult(
        items: [second],
        remoteError: ApiErrorType.connection,
      ));

      await cubit.loadTodos();

      expect(cubit.state.status, TodosStatus.success);
      expect(cubit.state.todos, [second]);
      expect(cubit.state.remoteError, ApiErrorType.connection);
      expect(cubit.state.isPartial, isTrue);
      expect(cubit.state.errorType, isNull);

      stubLoad((_) async => TodosLoadResult(items: todos));
      await cubit.refreshTodos();

      expect(cubit.state.todos, todos);
      expect(cubit.state.remoteError, isNull);
      expect(cubit.state.isPartial, isFalse);
    });

    test('keeps existing data during refresh and replaces it on success',
        () async {
      await cubit.initialize();

      final pending = Completer<TodosLoadResult>();
      stubLoad((_) => pending.future);

      final request = cubit.refreshTodos();

      expect(cubit.state.isRefreshing, isTrue);
      expect(cubit.state.isSuccess, isTrue);
      expect(cubit.state.todos, todos);

      pending.complete(TodosLoadResult(items: [second]));

      await request;

      expect(cubit.state.todos, [second]);
      expect(cubit.state.isRefreshing, isFalse);
    });

    test('maps load failure and recovers on retry', () async {
      stubLoad((_) async {
        throw const ApiException(type: ApiErrorType.server);
      });

      await cubit.loadTodos();

      expect(cubit.state.isFailure, isTrue);
      expect(cubit.state.errorType, ApiErrorType.server);
      expect(cubit.state.isRefreshing, isFalse);

      stubLoad((_) async => TodosLoadResult(items: todos));
      await cubit.loadTodos();

      expect(cubit.state.isSuccess, isTrue);
      expect(cubit.state.errorType, isNull);
    });

    test('retains previously loaded todos after refresh failure', () async {
      await cubit.initialize();

      stubLoad((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.refreshTodos();

      expect(cubit.state.isFailure, isTrue);
      expect(cubit.state.errorType, ApiErrorType.timeout);
      expect(cubit.state.todos, todos);
      expect(cubit.state.isRefreshing, isFalse);
    });

    test('cancels older request and ignores late load response', () async {
      final pending = Completer<TodosLoadResult>();
      late CancelToken oldToken;

      stubLoad((invocation) {
        oldToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final oldRequest = cubit.loadTodos();

      stubLoad((_) async => TodosLoadResult(items: [second]));
      await cubit.loadTodos();

      expect(oldToken.isCancelled, isTrue);

      pending.complete(TodosLoadResult(items: todos));
      await oldRequest;

      expect(cubit.state.todos, [second]);
      expect(cubit.state.isSuccess, isTrue);
    });

    test('closing cancels pending load and ignores late error', () async {
      final pending = Completer<TodosLoadResult>();
      late CancelToken token;

      stubLoad((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.loadTodos();

      await cubit.close();

      expect(token.isCancelled, isTrue);

      pending.completeError(
        const ApiException(type: ApiErrorType.connection),
      );

      await request;
      expect(cubit.isClosed, isTrue);
    });
  });

  group('TodosCubit - Local filtering and statistics', () {
    test('computes statistics for empty and loaded todo list', () async {
      expect(cubit.state.totalTodos, 0);
      expect(cubit.state.completedTodos, 0);
      expect(cubit.state.pendingTodos, 0);
      expect(cubit.state.completionRate, 0);

      await cubit.initialize();

      expect(cubit.state.totalTodos, 3);
      expect(cubit.state.completedTodos, 1);
      expect(cubit.state.pendingTodos, 2);
      expect(cubit.state.completionRate, closeTo(1 / 3, 0.00001));
    });

    test('searches locally ignoring case and surrounding whitespace',
        () async {
      await cubit.initialize();

      cubit.setQuery('  CHECK  ');

      expect(cubit.state.hasFilters, isTrue);
      expect(cubit.state.filteredTodos, [first, third]);
      expect(cubit.state.filteredCount, 2);
      expect(cubit.state.totalTodos, 3);

      verify(
        () => repository.fetchTodos(
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('combines completion, user and search filters', () async {
      await cubit.initialize();

      cubit.setStatusFilter(TodoStatusFilter.pending);
      expect(cubit.state.filteredTodos, [first, third]);

      cubit.setUserFilter('  remote:5  ');
      expect(cubit.state.userKeyFilter, userKey);
      expect(cubit.state.filteredTodos, [first]);

      cubit.setQuery('inventory');
      expect(cubit.state.filteredTodos, [first]);

      cubit.setStatusFilter(TodoStatusFilter.completed);
      expect(cubit.state.filteredTodos, isEmpty);

      cubit.setQuery('');
      expect(cubit.state.filteredTodos, [second]);
    });

    test('clears filters without fetching data again', () async {
      await cubit.initialize();

      cubit.setQuery('check');
      cubit.setStatusFilter(TodoStatusFilter.pending);
      cubit.setUserFilter(userKey);

      cubit.setUserFilter(' ');
      expect(cubit.state.userKeyFilter, isNull);

      cubit.setUserFilter(secondUserKey);
      cubit.clearFilters();

      expect(cubit.state.query, '');
      expect(cubit.state.statusFilter, TodoStatusFilter.all);
      expect(cubit.state.userKeyFilter, isNull);
      expect(cubit.state.hasFilters, isFalse);
      expect(cubit.state.filteredTodos, todos);

      verify(
        () => repository.fetchTodos(
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('protects underlying and filtered lists from mutation', () {
      final source = [first, second];
      final state = TodosState(todos: source);

      source.clear();

      expect(state.todos, [first, second]);
      expect(state.filteredTodos, [first, second]);
      expect(() => state.todos.clear(), throwsUnsupportedError);
      expect(() => state.filteredTodos.clear(), throwsUnsupportedError);
    });
  });

  group('TodosCubit - Todo actions', () {
    test('creates todo and inserts it at beginning of list', () async {
      await cubit.initialize();

      final pending = Completer<TodoModel>();
      stubCreate((_) => pending.future);

      final request = createTodo();

      expect(cubit.state.isCreating, isTrue);
      expect(cubit.state.isBusy, isTrue);
      expect(cubit.state.action, TodoAction.create);

      pending.complete(created);

      expect(await request, same(created));
      expect(cubit.state.todos, [created, ...todos]);
      expect(cubit.state.actionTodo, created);
      expect(cubit.state.actionStatus, TodoActionStatus.success);
      expect(cubit.state.isBusy, isFalse);
    });

    test('updates existing todo in place without duplication', () async {
      await cubit.initialize();

      final result = await cubit.updateTodo(
        original: first,
        title: 'Updated task',
        userKey: userKey,
        completed: false,
      );

      expect(result, updated);
      expect(cubit.state.todos, [updated, second, third]);
      expect(cubit.state.totalTodos, 3);
      expect(cubit.state.action, TodoAction.update);
      expect(cubit.state.actionTargetKey, first.recordKey);
    });

    test('updates completion state and recalculates statistics', () async {
      await cubit.initialize();

      final pending = Completer<TodoModel>();

      when(
        () => repository.setCompleted(todo: first, completed: true),
      ).thenAnswer((_) => pending.future);

      final request = cubit.setCompleted(first, true);

      expect(cubit.state.isChangingCompletion, isTrue);
      expect(cubit.state.isTodoBusy(first.recordKey), isTrue);
      expect(cubit.state.isTodoBusy(second.recordKey), isFalse);

      pending.complete(completed);

      expect(await request, completed);
      expect(cubit.state.todos, [completed, second, third]);
      expect(cubit.state.completedTodos, 2);
      expect(cubit.state.pendingTodos, 1);
    });

    test('deletes selected todo without changing other todos', () async {
      await cubit.initialize();

      final pending = Completer<void>();

      when(() => repository.deleteTodo(first))
          .thenAnswer((_) => pending.future);

      final request = cubit.deleteTodo(first);

      expect(cubit.state.isDeleting, isTrue);
      expect(cubit.state.isTodoBusy(first.recordKey), isTrue);

      pending.complete();

      expect(await request, isTrue);
      expect(cubit.state.todos, [second, third]);
      expect(cubit.state.actionTodo, first);
      expect(cubit.state.actionStatus, TodoActionStatus.success);
    });

    test('keeps list unchanged when delete fails', () async {
      await cubit.initialize();

      when(() => repository.deleteTodo(first)).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.forbidden);
      });

      expect(await cubit.deleteTodo(first), isFalse);

      expect(cubit.state.todos, todos);
      expect(cubit.state.actionStatus, TodoActionStatus.failure);
      expect(cubit.state.actionError, ApiErrorType.forbidden);

      cubit.clearAction();

      expect(cubit.state.actionStatus, TodoActionStatus.idle);
      expect(cubit.state.actionError, isNull);
      expect(cubit.state.actionTargetKey, isNull);
      expect(cubit.state.actionTodo, isNull);
    });

    test('maps invalid input into validation action failure', () async {
      await cubit.initialize();

      stubCreate((_) async {
        throw ArgumentError('Invalid title');
      });

      expect(await createTodo(), isNull);
      expect(cubit.state.actionError, ApiErrorType.validation);
      expect(cubit.state.todos, todos);
    });

    test('maps Dio action failure', () async {
      await cubit.initialize();

      stubCreate((_) async {
        throw DioException(
          requestOptions: RequestOptions(path: '/todos'),
          type: DioExceptionType.connectionError,
        );
      });

      expect(await createTodo(), isNull);
      expect(cubit.state.actionError, ApiErrorType.connection);
    });

    test('maps unexpected action failure and retries successfully', () async {
      await cubit.initialize();

      stubCreate((_) async {
        throw StateError('Database unavailable');
      });

      expect(await createTodo(), isNull);
      expect(cubit.state.actionError, ApiErrorType.unknown);

      stubCreate((_) async => created);

      expect(await createTodo(), created);
      expect(cubit.state.actionError, isNull);
      expect(cubit.state.actionStatus, TodoActionStatus.success);
      expect(cubit.state.todos, [created, ...todos]);
    });

    test('blocks overlapping actions and loads while action is pending',
        () async {
      await cubit.initialize();

      final pending = Completer<TodoModel>();
      stubCreate((_) => pending.future);

      final request = createTodo();

      expect(await createTodo(), isNull);
      expect(await cubit.setCompleted(first, true), isNull);
      expect(await cubit.deleteTodo(first), isFalse);

      await cubit.loadTodos();
      await cubit.refreshTodos();
      cubit.clearAction();

      expect(cubit.state.isCreating, isTrue);

      pending.complete(created);
      expect(await request, created);

      verify(
        () => repository.createTodo(
          title: 'New task',
          userKey: userKey,
          completed: false,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);

      verifyNever(() => repository.deleteTodo(first));

      verify(
        () => repository.fetchTodos(
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('blocks mutations while first load or refresh is pending', () async {
      final initialPending = Completer<TodosLoadResult>();
      stubLoad((_) => initialPending.future);

      final initial = cubit.loadTodos();
      expect(cubit.state.isLoading, isTrue);
      expect(await createTodo(), isNull);

      initialPending.complete(TodosLoadResult(items: todos));
      await initial;

      final refreshPending = Completer<TodosLoadResult>();
      stubLoad((_) => refreshPending.future);

      final refresh = cubit.refreshTodos();
      expect(cubit.state.isRefreshing, isTrue);
      expect(await createTodo(), isNull);
      expect(await cubit.deleteTodo(first), isFalse);

      refreshPending.complete(TodosLoadResult(items: todos));
      await refresh;

      verifyNever(
        () => repository.createTodo(
          title: 'New task',
          userKey: userKey,
          completed: false,
          cancelToken: any(named: 'cancelToken'),
        ),
      );
    });

    test('clearAction resets successful mutation feedback only', () async {
      await cubit.initialize();

      await createTodo();
      cubit.clearAction();

      expect(cubit.state.actionStatus, TodoActionStatus.idle);
      expect(cubit.state.action, isNull);
      expect(cubit.state.actionTodo, isNull);
      expect(cubit.state.actionTargetKey, isNull);
      expect(cubit.state.todos, [created, ...todos]);
    });

    test('closing cancels active mutation and ignores late result', () async {
      await cubit.initialize();

      final pending = Completer<TodoModel>();
      late CancelToken token;

      stubCreate((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = createTodo();

      await cubit.close();

      expect(token.isCancelled, isTrue);

      pending.complete(created);

      expect(await request, isNull);
      expect(cubit.state.todos, todos);
      expect(cubit.isClosed, isTrue);
    });
  });
}
