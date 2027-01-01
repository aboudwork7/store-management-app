import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/carts/data/dao/cart_draft_dao.dart';
import 'package:store/features/carts/data/datasources/carts_remote_datasource.dart';
import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/cart_model.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';
import 'package:store/features/carts/domain/cart_validator.dart';
import 'package:store/features/carts/presentation/cubit/carts_cubit.dart';
import 'package:store/features/carts/presentation/cubit/carts_state.dart';

class MockCartsRepository extends Mock implements CartsRepository {}

class MockCartModel extends Mock implements CartModel {}

void main() {
  const pageSize = 20;
  final now = DateTime.utc(2026, 1, 1);

  CartModel remoteCart(int id) {
    final cart = MockCartModel();
    when(() => cart.id).thenReturn(id);
    return cart;
  }

  CartDraftModel localDraft(
    int id, {
    CartDraftStatus status = CartDraftStatus.draft,
  }) {
    return CartDraftModel(
      id: id,
      accountId: 1,
      customerKey: 'remote:5',
      customerName: 'Ahmed Ali',
      status: status,
      createdAt: now,
      updatedAt: now,
      items: [
        CartItemModel(
          productKey: 'remote:10',
          productName: 'Keyboard',
          unitPriceMinor: 2500,
          quantity: 2,
        ),
      ],
    );
  }

  final cart1 = remoteCart(101);
  final cart2 = remoteCart(102);
  final cart3 = remoteCart(103);
  final updatedCart2 = remoteCart(102);

  final draft1 = localDraft(1);
  final draft2 = localDraft(2);
  final invoicedDraft = localDraft(3, status: CartDraftStatus.invoiced);

  CartsPage page(
    List<CartModel> items, {
    int total = 4,
    int skip = 0,
  }) {
    return CartsPage(
      carts: items,
      total: total,
      skip: skip,
      limit: pageSize,
    );
  }

  final firstPage = page([cart1, cart2]);
  final secondPage = page([updatedCart2, cart3], skip: 2);

  late MockCartsRepository repository;
  late CartsCubit cubit;

  setUpAll(() {
    registerFallbackValue(CancelToken());
    registerFallbackValue(CartDraftStatus.draft);
  });

  void stubRemote(Future<CartsPage> Function(Invocation) operation) {
    when(
      () => repository.fetchRemoteCarts(
        limit: pageSize,
        skip: any(named: 'skip'),
        userId: any(named: 'userId'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(operation);
  }

  void stubDrafts(Future<List<CartDraftModel>> Function() operation) {
    when(
      () => repository.getDrafts(status: any(named: 'status')),
    ).thenAnswer((_) => operation());
  }

  void verifyRemoteCall({
    int skip = 0,
    int? userId,
    int count = 1,
  }) {
    verify(
      () => repository.fetchRemoteCarts(
        limit: pageSize,
        skip: skip,
        userId: userId,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).called(count);
  }

  void verifyNoRemoteCall() {
    verifyNever(
      () => repository.fetchRemoteCarts(
        limit: pageSize,
        skip: any(named: 'skip'),
        userId: any(named: 'userId'),
        cancelToken: any(named: 'cancelToken'),
      ),
    );
  }

  setUp(() {
    repository = MockCartsRepository();

    stubRemote((_) async => firstPage);
    stubDrafts(() async => [draft1, draft2]);

    when(() => repository.deleteDraft(1)).thenAnswer((_) async {});
    when(() => repository.deleteDraft(2)).thenAnswer((_) async {});

    cubit = CartsCubit(repository);
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  group('CartsCubit - Initialization', () {
    test('starts with initial state', () {
      expect(cubit.state, CartsState());
      expect(cubit.state.remoteStatus, CartsStatus.initial);
      expect(cubit.state.draftsStatus, CartsStatus.initial);
      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.deletingDraftIds, isEmpty);
    });

    test('initializes both remote and local sections', () async {
      await cubit.initialize();

      expect(cubit.state.remoteStatus, CartsStatus.success);
      expect(cubit.state.draftsStatus, CartsStatus.success);
      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.drafts, [draft1, draft2]);
      expect(cubit.state.remoteTotal, 4);
      expect(cubit.state.remoteNextSkip, firstPage.nextSkip);
      expect(cubit.state.hasMore, firstPage.hasMore);

      verifyRemoteCall();
      verify(() => repository.getDrafts(status: null)).called(1);
    });

    test('loads remote carts and local drafts concurrently', () async {
      final remotePending = Completer<CartsPage>();
      final draftPending = Completer<List<CartDraftModel>>();

      stubRemote((_) => remotePending.future);
      stubDrafts(() => draftPending.future);

      final request = cubit.initialize();

      expect(cubit.state.remoteStatus, CartsStatus.loading);
      expect(cubit.state.draftsStatus, CartsStatus.loading);

      final remoteReady = cubit.stream.firstWhere(
        (state) => state.remoteStatus == CartsStatus.success,
      );

      remotePending.complete(firstPage);
      await remoteReady.timeout(const Duration(seconds: 5));

      expect(cubit.state.draftsStatus, CartsStatus.loading);
      expect(cubit.state.remoteCarts, [cart1, cart2]);

      draftPending.complete([draft1]);
      await request;

      expect(cubit.state.draftsStatus, CartsStatus.success);
      expect(cubit.state.drafts, [draft1]);
    });

    test('remote failure does not prevent local drafts from loading', () async {
      stubRemote((_) async {
        throw const ApiException(type: ApiErrorType.connection);
      });

      await cubit.initialize();

      expect(cubit.state.remoteStatus, CartsStatus.failure);
      expect(cubit.state.remoteErrorType, ApiErrorType.connection);
      expect(cubit.state.draftsStatus, CartsStatus.success);
      expect(cubit.state.drafts, [draft1, draft2]);
    });

    test('local failure does not prevent remote carts from loading', () async {
      stubDrafts(() async {
        throw StateError('Database unavailable');
      });

      await cubit.initialize();

      expect(cubit.state.draftsStatus, CartsStatus.failure);
      expect(cubit.state.draftsErrorType, ApiErrorType.unknown);
      expect(cubit.state.remoteStatus, CartsStatus.success);
      expect(cubit.state.remoteCarts, [cart1, cart2]);
    });

    test('refreshes both sections while retaining current data', () async {
      await cubit.initialize();

      final remotePending = Completer<CartsPage>();
      final localPending = Completer<List<CartDraftModel>>();

      stubRemote((_) => remotePending.future);
      stubDrafts(() => localPending.future);

      final request = cubit.refreshAll();

      expect(cubit.state.isRefreshingRemote, isTrue);
      expect(cubit.state.isRefreshingDrafts, isTrue);
      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.drafts, [draft1, draft2]);

      remotePending.complete(page([cart3], total: 1));
      localPending.complete([draft2]);

      await request;

      expect(cubit.state.isRefreshingRemote, isFalse);
      expect(cubit.state.isRefreshingDrafts, isFalse);
      expect(cubit.state.remoteCarts, [cart3]);
      expect(cubit.state.drafts, [draft2]);
    });
  });

  group('CartsCubit - Remote loading', () {
    test('emits remote loading then success', () async {
      final states = expectLater(
        cubit.stream.map((state) => state.remoteStatus),
        emitsInOrder([CartsStatus.loading, CartsStatus.success]),
      );

      await cubit.loadRemoteCarts();
      await states;

      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.remoteTotal, 4);
      expect(cubit.state.remoteNextSkip, 2);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.remoteErrorType, isNull);
    });

    test('returns success with empty page and no more carts', () async {
      stubRemote((_) async => page([], total: 0));

      await cubit.loadRemoteCarts();

      expect(cubit.state.remoteStatus, CartsStatus.success);
      expect(cubit.state.remoteCarts, isEmpty);
      expect(cubit.state.remoteTotal, 0);
      expect(cubit.state.remoteNextSkip, 0);
      expect(cubit.state.hasMore, isFalse);
    });

    test('keeps data and pagination during remote refresh', () async {
      await cubit.loadRemoteCarts();

      final pending = Completer<CartsPage>();
      stubRemote((_) => pending.future);

      final request = cubit.refreshRemote();

      expect(cubit.state.remoteStatus, CartsStatus.success);
      expect(cubit.state.isRefreshingRemote, isTrue);
      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.remoteNextSkip, 2);
      expect(cubit.state.remoteTotal, 4);

      pending.complete(page([cart3], total: 1));
      await request;

      expect(cubit.state.remoteCarts, [cart3]);
      expect(cubit.state.remoteTotal, 1);
      expect(cubit.state.remoteNextSkip, 1);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isRefreshingRemote, isFalse);
    });

    test('preserves remote data after failed refresh and clears on retry',
        () async {
      await cubit.loadRemoteCarts();

      stubRemote((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.refreshRemote();

      expect(cubit.state.remoteStatus, CartsStatus.success);
      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.remoteErrorType, ApiErrorType.timeout);
      expect(cubit.state.isRefreshingRemote, isFalse);

      stubRemote((_) async => page([cart3], total: 1));
      await cubit.refreshRemote();

      expect(cubit.state.remoteErrorType, isNull);
      expect(cubit.state.remoteCarts, [cart3]);
    });

    test('refresh after initial failure starts a fresh load', () async {
      stubRemote((_) async {
        throw const ApiException(type: ApiErrorType.server);
      });

      await cubit.loadRemoteCarts();

      expect(cubit.state.remoteStatus, CartsStatus.failure);
      expect(cubit.state.remoteErrorType, ApiErrorType.server);

      final pending = Completer<CartsPage>();
      stubRemote((_) => pending.future);

      final request = cubit.refreshRemote();

      expect(cubit.state.remoteStatus, CartsStatus.loading);
      expect(cubit.state.isRefreshingRemote, isFalse);
      expect(cubit.state.remoteErrorType, isNull);

      pending.complete(firstPage);
      await request;

      expect(cubit.state.remoteStatus, CartsStatus.success);
    });

    test('ordinary reload clears old remote carts and pagination', () async {
      await cubit.loadRemoteCarts();

      final pending = Completer<CartsPage>();
      stubRemote((_) => pending.future);

      final request = cubit.loadRemoteCarts();

      expect(cubit.state.remoteStatus, CartsStatus.loading);
      expect(cubit.state.remoteCarts, isEmpty);
      expect(cubit.state.remoteTotal, 0);
      expect(cubit.state.remoteNextSkip, 0);
      expect(cubit.state.hasMore, isFalse);

      pending.complete(firstPage);
      await request;
    });

    test('cancels previous request and ignores outdated remote response',
        () async {
      final oldPending = Completer<CartsPage>();
      late CancelToken oldToken;

      stubRemote((invocation) {
        oldToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return oldPending.future;
      });

      final oldRequest = cubit.loadRemoteCarts();

      stubRemote((_) async => page([cart3], total: 1));
      await cubit.loadRemoteCarts();

      expect(oldToken.isCancelled, isTrue);

      oldPending.complete(firstPage);
      await oldRequest;

      expect(cubit.state.remoteCarts, [cart3]);
      expect(cubit.state.remoteTotal, 1);
    });

    test('ignores outdated remote error after newer request', () async {
      final oldPending = Completer<CartsPage>();
      stubRemote((_) => oldPending.future);

      final oldRequest = cubit.loadRemoteCarts();

      stubRemote((_) async => page([cart3], total: 1));
      await cubit.loadRemoteCarts();

      oldPending.completeError(
        const ApiException(type: ApiErrorType.connection),
      );

      await oldRequest;

      expect(cubit.state.remoteStatus, CartsStatus.success);
      expect(cubit.state.remoteCarts, [cart3]);
      expect(cubit.state.remoteErrorType, isNull);
    });

    test('closing cancels remote request and ignores late result', () async {
      final pending = Completer<CartsPage>();
      late CancelToken token;

      stubRemote((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.loadRemoteCarts();

      await cubit.close();
      expect(token.isCancelled, isTrue);

      pending.complete(firstPage);
      await request;

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.remoteStatus, CartsStatus.loading);
    });
  });

  group('CartsCubit - Remote pagination and user filter', () {
    test('does not load more before first page', () async {
      await cubit.loadMoreRemote();

      verifyNoRemoteCall();
      expect(cubit.state, CartsState());
    });

    test('merges next page and replaces duplicate cart by ID', () async {
      await cubit.loadRemoteCarts();

      final pending = Completer<CartsPage>();
      stubRemote((_) => pending.future);

      final request = cubit.loadMoreRemote();

      expect(cubit.state.isLoadingMore, isTrue);
      expect(cubit.state.remoteCarts, [cart1, cart2]);

      pending.complete(secondPage);
      await request;

      expect(cubit.state.remoteCarts, [cart1, updatedCart2, cart3]);
      expect(cubit.state.remoteCarts[1], same(updatedCart2));
      expect(cubit.state.remoteTotal, 4);
      expect(cubit.state.remoteNextSkip, 4);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isLoadingMore, isFalse);

      verifyRemoteCall();
      verifyRemoteCall(skip: 2);
    });

    test('blocks duplicate load more requests while pending', () async {
      await cubit.loadRemoteCarts();

      final pending = Completer<CartsPage>();
      stubRemote((_) => pending.future);

      final request = cubit.loadMoreRemote();

      await cubit.loadMoreRemote();

      expect(cubit.state.isLoadingMore, isTrue);

      pending.complete(secondPage);
      await request;

      verifyRemoteCall(skip: 2);
    });

    test('does not load more when last page has been reached', () async {
      stubRemote((_) async => page([cart1], total: 1));

      await cubit.loadRemoteCarts();
      expect(cubit.state.hasMore, isFalse);

      await cubit.loadMoreRemote();

      verifyRemoteCall();
      verifyNoMoreInteractions(repository);
    });

    test('does not load more while first page is refreshing', () async {
      await cubit.loadRemoteCarts();

      final pending = Completer<CartsPage>();
      stubRemote((_) => pending.future);

      final request = cubit.refreshRemote();

      await cubit.loadMoreRemote();

      expect(cubit.state.isRefreshingRemote, isTrue);
      expect(cubit.state.isLoadingMore, isFalse);

      pending.complete(firstPage);
      await request;

      verifyRemoteCall(count: 2);
      verifyNoMoreInteractions(repository);
    });

    test('retains existing carts on pagination error and retries', () async {
      await cubit.loadRemoteCarts();

      stubRemote((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.loadMoreRemote();

      expect(cubit.state.remoteStatus, CartsStatus.success);
      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.remoteNextSkip, 2);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.loadMoreErrorType, ApiErrorType.timeout);
      expect(cubit.state.remoteErrorType, isNull);

      stubRemote((_) async => secondPage);

      await cubit.loadMoreRemote();

      expect(cubit.state.loadMoreErrorType, isNull);
      expect(cubit.state.remoteCarts, [cart1, updatedCart2, cart3]);
    });

    test('stops pagination when server offset does not advance', () async {
      await cubit.loadRemoteCarts();

      // Simulate a server that incorrectly restarts at offset zero.
      final repeatedPage = page([cart1, cart2], total: 4, skip: 0);

      expect(repeatedPage.hasMore, isTrue);
      expect(repeatedPage.nextSkip, 2);

      stubRemote((_) async => repeatedPage);
      await cubit.loadMoreRemote();

      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.hasMore, isFalse);
    });

    test('filters remote carts by user and clears filter', () async {
      await cubit.setRemoteUserFilter(5);

      expect(cubit.state.remoteUserId, 5);
      expect(cubit.state.remoteStatus, CartsStatus.success);
      verifyRemoteCall(userId: 5);

      await cubit.setRemoteUserFilter(5);
      verifyNoMoreInteractions(repository);

      await cubit.setRemoteUserFilter(null);

      expect(cubit.state.remoteUserId, isNull);
      verifyRemoteCall();
    });

    test('passes active user filter to next page request', () async {
      await cubit.setRemoteUserFilter(5);

      stubRemote((_) async => secondPage);
      await cubit.loadMoreRemote();

      verifyRemoteCall(userId: 5);
      verifyRemoteCall(skip: 2, userId: 5);

      expect(cubit.state.remoteUserId, 5);
      expect(cubit.state.remoteCarts, [cart1, updatedCart2, cart3]);
    });

    test('changing filter cancels pending pagination response', () async {
      await cubit.loadRemoteCarts();

      final pending = Completer<CartsPage>();
      late CancelToken oldToken;

      stubRemote((invocation) {
        oldToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.loadMoreRemote();

      stubRemote((_) async => page([cart3], total: 1));
      await cubit.setRemoteUserFilter(5);

      expect(oldToken.isCancelled, isTrue);

      pending.complete(secondPage);
      await request;

      expect(cubit.state.remoteUserId, 5);
      expect(cubit.state.remoteCarts, [cart3]);
      expect(cubit.state.isLoadingMore, isFalse);
    });

    test('refresh cancels pending pagination error', () async {
      await cubit.loadRemoteCarts();

      final pending = Completer<CartsPage>();
      stubRemote((_) => pending.future);

      final request = cubit.loadMoreRemote();

      stubRemote((_) async => page([cart3], total: 1));
      await cubit.refreshRemote();

      pending.completeError(
        const ApiException(type: ApiErrorType.connection),
      );

      await request;

      expect(cubit.state.remoteCarts, [cart3]);
      expect(cubit.state.loadMoreErrorType, isNull);
      expect(cubit.state.isLoadingMore, isFalse);
    });
  });

  group('CartsCubit - Local drafts', () {
    test('emits drafts loading then success', () async {
      final states = expectLater(
        cubit.stream.map((state) => state.draftsStatus),
        emitsInOrder([CartsStatus.loading, CartsStatus.success]),
      );

      await cubit.loadDrafts();
      await states;

      expect(cubit.state.drafts, [draft1, draft2]);
      expect(cubit.state.draftsErrorType, isNull);
      expect(cubit.state.remoteStatus, CartsStatus.initial);

      verify(() => repository.getDrafts(status: null)).called(1);
    });

    test('maps draft validation error', () async {
      stubDrafts(() async {
        throw CartDraftValidationException([
          CartValidationIssue.alreadyInvoiced,
        ]);
      });

      await cubit.loadDrafts();

      expect(cubit.state.draftsStatus, CartsStatus.failure);
      expect(cubit.state.draftsErrorType, ApiErrorType.validation);
    });

    test('keeps previous drafts while refreshing', () async {
      await cubit.loadDrafts();

      final pending = Completer<List<CartDraftModel>>();
      stubDrafts(() => pending.future);

      final request = cubit.refreshDrafts();

      expect(cubit.state.draftsStatus, CartsStatus.success);
      expect(cubit.state.isRefreshingDrafts, isTrue);
      expect(cubit.state.drafts, [draft1, draft2]);

      pending.complete([draft2]);
      await request;

      expect(cubit.state.drafts, [draft2]);
      expect(cubit.state.isRefreshingDrafts, isFalse);
    });

    test('retains drafts after refresh failure and clears error on retry',
        () async {
      await cubit.loadDrafts();

      stubDrafts(() async {
        throw const ApiException(type: ApiErrorType.connection);
      });

      await cubit.refreshDrafts();

      expect(cubit.state.draftsStatus, CartsStatus.success);
      expect(cubit.state.drafts, [draft1, draft2]);
      expect(cubit.state.draftsErrorType, ApiErrorType.connection);
      expect(cubit.state.isRefreshingDrafts, isFalse);

      stubDrafts(() async => [draft2]);
      await cubit.refreshDrafts();

      expect(cubit.state.drafts, [draft2]);
      expect(cubit.state.draftsErrorType, isNull);
    });

    test('refresh after initial drafts failure clears previous error',
        () async {
      stubDrafts(() async {
        throw StateError('Database error');
      });

      await cubit.loadDrafts();
      expect(cubit.state.draftsStatus, CartsStatus.failure);

      final pending = Completer<List<CartDraftModel>>();
      stubDrafts(() => pending.future);

      final request = cubit.refreshDrafts();

      expect(cubit.state.draftsStatus, CartsStatus.loading);
      expect(cubit.state.isRefreshingDrafts, isFalse);
      expect(cubit.state.draftsErrorType, isNull);

      pending.complete([draft1]);
      await request;

      expect(cubit.state.draftsStatus, CartsStatus.success);
      expect(cubit.state.drafts, [draft1]);
    });

    test('filters local drafts by status and clears filter', () async {
      when(
        () => repository.getDrafts(status: CartDraftStatus.invoiced),
      ).thenAnswer((_) async => [invoicedDraft]);

      await cubit.setDraftFilter(CartDraftStatus.invoiced);

      expect(cubit.state.draftFilter, CartDraftStatus.invoiced);
      expect(cubit.state.drafts, [invoicedDraft]);

      verify(
        () => repository.getDrafts(status: CartDraftStatus.invoiced),
      ).called(1);

      await cubit.setDraftFilter(CartDraftStatus.invoiced);
      verifyNoMoreInteractions(repository);

      await cubit.setDraftFilter(null);

      expect(cubit.state.draftFilter, isNull);
      expect(cubit.state.drafts, [draft1, draft2]);

      verify(() => repository.getDrafts(status: null)).called(1);
    });

    test('ignores outdated successful drafts response', () async {
      final pending = Completer<List<CartDraftModel>>();
      stubDrafts(() => pending.future);

      final oldRequest = cubit.loadDrafts();

      stubDrafts(() async => [invoicedDraft]);
      await cubit.setDraftFilter(CartDraftStatus.invoiced);

      pending.complete([draft1, draft2]);
      await oldRequest;

      expect(cubit.state.drafts, [invoicedDraft]);
      expect(cubit.state.draftFilter, CartDraftStatus.invoiced);
    });

    test('ignores outdated failed drafts response', () async {
      final pending = Completer<List<CartDraftModel>>();
      stubDrafts(() => pending.future);

      final oldRequest = cubit.loadDrafts();

      stubDrafts(() async => [draft2]);
      await cubit.loadDrafts();

      pending.completeError(StateError('Old request failed'));
      await oldRequest;

      expect(cubit.state.draftsStatus, CartsStatus.success);
      expect(cubit.state.drafts, [draft2]);
      expect(cubit.state.draftsErrorType, isNull);
    });

    test('ignores drafts response after cubit is closed', () async {
      final pending = Completer<List<CartDraftModel>>();
      stubDrafts(() => pending.future);

      final request = cubit.loadDrafts();

      await cubit.close();
      pending.complete([draft1]);

      await request;

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.draftsStatus, CartsStatus.loading);
    });
  });

  group('CartsCubit - Delete draft', () {
    test('deletes draft and refreshes local section', () async {
      await cubit.initialize();

      final pending = Completer<void>();
      final refresh = Completer<List<CartDraftModel>>();

      when(() => repository.deleteDraft(1))
          .thenAnswer((_) => pending.future);

      stubDrafts(() => refresh.future);

      final request = cubit.deleteDraft(1);

      expect(cubit.state.isDeletingDraft(1), isTrue);
      expect(cubit.state.isDeletingDraft(2), isFalse);

      final refreshing = cubit.stream.firstWhere(
        (state) => state.isRefreshingDrafts,
      );

      pending.complete();

      await refreshing.timeout(const Duration(seconds: 5));

      expect(cubit.state.drafts, [draft2]);
      expect(cubit.state.isDeletingDraft(1), isFalse);

      refresh.complete([draft2]);

      expect(await request, isTrue);
      expect(cubit.state.drafts, [draft2]);
      expect(cubit.state.remoteCarts, [cart1, cart2]);
      expect(cubit.state.deleteErrorType, isNull);
      expect(cubit.state.isRefreshingDrafts, isFalse);

      verify(() => repository.deleteDraft(1)).called(1);
      verify(() => repository.getDrafts(status: null)).called(2);
    });

    test('blocks duplicate deletion of same draft', () async {
      await cubit.loadDrafts();

      final pending = Completer<void>();

      when(() => repository.deleteDraft(1))
          .thenAnswer((_) => pending.future);

      final request = cubit.deleteDraft(1);

      expect(await cubit.deleteDraft(1), isFalse);

      stubDrafts(() async => [draft2]);
      pending.complete();

      expect(await request, isTrue);
      verify(() => repository.deleteDraft(1)).called(1);
    });

    test('supports concurrent deletion of different draft IDs', () async {
      await cubit.loadDrafts();

      final first = Completer<void>();
      final second = Completer<void>();
      final persisted = [draft1, draft2];

      when(() => repository.deleteDraft(1)).thenAnswer((_) async {
        await first.future;
        persisted.remove(draft1);
      });

      when(() => repository.deleteDraft(2)).thenAnswer((_) async {
        await second.future;
        persisted.remove(draft2);
      });

      stubDrafts(() async => List<CartDraftModel>.from(persisted));

      final request1 = cubit.deleteDraft(1);
      final request2 = cubit.deleteDraft(2);

      expect(cubit.state.deletingDraftIds, {1, 2});

      second.complete();
      expect(await request2, isTrue);
      expect(cubit.state.deletingDraftIds, {1});
      expect(cubit.state.drafts, [draft1]);

      first.complete();
      expect(await request1, isTrue);

      expect(cubit.state.deletingDraftIds, isEmpty);
      expect(cubit.state.drafts, isEmpty);
    });

    test('reports deletion validation error without removing draft',
        () async {
      await cubit.loadDrafts();

      when(() => repository.deleteDraft(1)).thenAnswer((_) async {
        throw CartDraftValidationException([
          CartValidationIssue.alreadyInvoiced,
        ]);
      });

      expect(await cubit.deleteDraft(1), isFalse);

      expect(cubit.state.drafts, [draft1, draft2]);
      expect(cubit.state.deleteErrorType, ApiErrorType.validation);
      expect(cubit.state.deleteErrorId, 1);
      expect(cubit.state.deletingDraftIds, isEmpty);

      cubit.clearDeleteError();

      expect(cubit.state.deleteErrorType, isNull);
      expect(cubit.state.deleteErrorId, isNull);
    });

    test('reports API deletion failure and allows retry', () async {
      await cubit.loadDrafts();

      when(() => repository.deleteDraft(1)).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.forbidden);
      });

      expect(await cubit.deleteDraft(1), isFalse);
      expect(cubit.state.deleteErrorType, ApiErrorType.forbidden);
      expect(cubit.state.deleteErrorId, 1);

      when(() => repository.deleteDraft(1)).thenAnswer((_) async {});
      stubDrafts(() async => [draft2]);

      expect(await cubit.deleteDraft(1), isTrue);

      expect(cubit.state.drafts, [draft2]);
      expect(cubit.state.deleteErrorType, isNull);
      expect(cubit.state.deleteErrorId, isNull);
    });

    test('maps unexpected delete error to unknown', () async {
      await cubit.loadDrafts();

      when(() => repository.deleteDraft(1)).thenAnswer((_) async {
        throw StateError('Database failure');
      });

      expect(await cubit.deleteDraft(1), isFalse);
      expect(cubit.state.deleteErrorType, ApiErrorType.unknown);
      expect(cubit.state.deleteErrorId, 1);
      expect(cubit.state.isDeletingDraft(1), isFalse);
    });

    test('successful delete retains removal when list refresh fails',
        () async {
      await cubit.loadDrafts();

      stubDrafts(() async {
        throw StateError('Refresh failure');
      });

      expect(await cubit.deleteDraft(1), isTrue);

      expect(cubit.state.drafts, [draft2]);
      expect(cubit.state.draftsErrorType, ApiErrorType.unknown);
      expect(cubit.state.deleteErrorType, isNull);
      expect(cubit.state.deletingDraftIds, isEmpty);
    });

    test('ignores late successful delete after close', () async {
      final pending = Completer<void>();

      when(() => repository.deleteDraft(1))
          .thenAnswer((_) => pending.future);

      final request = cubit.deleteDraft(1);

      await cubit.close();
      pending.complete();

      expect(await request, isTrue);
      expect(cubit.isClosed, isTrue);
      verifyNever(() => repository.getDrafts(status: any(named: 'status')));
    });

    test('ignores late failed delete after close', () async {
      final pending = Completer<void>();

      when(() => repository.deleteDraft(1))
          .thenAnswer((_) => pending.future);

      final request = cubit.deleteDraft(1);

      await cubit.close();
      pending.completeError(StateError('Delete failed'));

      expect(await request, isFalse);
      expect(cubit.isClosed, isTrue);
    });

    test('does not start new operations after close', () async {
      await cubit.close();

      await cubit.initialize();
      await cubit.refreshAll();
      await cubit.loadMoreRemote();
      await cubit.setRemoteUserFilter(5);
      await cubit.setDraftFilter(CartDraftStatus.invoiced);

      expect(await cubit.deleteDraft(1), isFalse);

      cubit.clearDeleteError();

      expect(cubit.state, CartsState());
      verifyZeroInteractions(repository);
    });
  });

  group('CartsState - State helpers', () {
    test('protects collection fields from external mutation', () {
      final remote = <CartModel>[cart1];
      final drafts = <CartDraftModel>[draft1];
      final deleting = <int>{1};

      final state = CartsState(
        remoteCarts: remote,
        drafts: drafts,
        deletingDraftIds: deleting,
      );

      remote.clear();
      drafts.clear();
      deleting.clear();

      expect(state.remoteCarts, [cart1]);
      expect(state.drafts, [draft1]);
      expect(state.deletingDraftIds, {1});
      expect(state.isDeletingDraft(1), isTrue);
      expect(state.isDeletingDraft(2), isFalse);

      expect(() => state.remoteCarts.clear(), throwsUnsupportedError);
      expect(() => state.drafts.clear(), throwsUnsupportedError);
      expect(() => state.deletingDraftIds.clear(), throwsUnsupportedError);
    });

    test('copyWith clears filters and error fields', () {
      final state = CartsState(
        remoteUserId: 5,
        draftFilter: CartDraftStatus.invoiced,
        remoteErrorType: ApiErrorType.connection,
        draftsErrorType: ApiErrorType.unknown,
        loadMoreErrorType: ApiErrorType.timeout,
        deleteErrorType: ApiErrorType.validation,
        deleteErrorId: 1,
      );

      final cleared = state.copyWith(
        clearRemoteUserId: true,
        clearDraftFilter: true,
        clearRemoteError: true,
        clearDraftsError: true,
        clearLoadMoreError: true,
        clearDeleteError: true,
      );

      expect(cleared, CartsState());
    });
  });
}
