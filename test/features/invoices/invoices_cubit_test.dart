import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/carts/domain/cart_validator.dart';
import 'package:store/features/invoices/data/dao/invoice_dao.dart';
import 'package:store/features/invoices/data/models/invoice_item_model.dart';
import 'package:store/features/invoices/data/models/invoice_model.dart';
import 'package:store/features/invoices/data/repositories/invoices_repository.dart';
import 'package:store/features/invoices/domain/invoice_generator.dart';
import 'package:store/features/invoices/presentation/cubit/invoices_cubit.dart';
import 'package:store/features/invoices/presentation/cubit/invoices_state.dart';

class MockInvoicesRepository extends Mock implements InvoicesRepository {}

void main() {
  final start = DateTime.utc(2026, 1, 1);
  final end = DateTime.utc(2026, 2, 1);

  InvoiceModel makeInvoice({
    int id = 11,
    int cartId = 7,
    InvoiceStatus status = InvoiceStatus.draft,
  }) {
    return InvoiceModel(
      id: id,
      accountId: 1,
      sourceCartId: cartId,
      invoiceNumber: 'INV-1-${cartId.toString().padLeft(6, '0')}',
      customerKey: 'remote:5',
      customerName: 'Ahmed Ali',
      subtotalMinor: 5000,
      discountMinor: 500,
      totalMinor: 4500,
      status: status,
      createdAt: start,
      items: [
        InvoiceItemModel(
          productKey: 'remote:10',
          productName: 'Keyboard',
          unitPriceMinor: 2500,
          quantity: 2,
        ),
      ],
    );
  }

  final invoice = makeInvoice();
  final otherInvoice = makeInvoice(id: 22, cartId: 8);
  final approved = invoice.copyWith(status: InvoiceStatus.approved);
  final cancelled = invoice.copyWith(status: InvoiceStatus.cancelled);

  late MockInvoicesRepository repository;
  late InvoicesCubit cubit;

  setUpAll(() {
    registerFallbackValue(InvoiceStatus.draft);
    registerFallbackValue(DateTime.utc(2026));
    registerFallbackValue(CancelToken());
  });

  setUp(() {
    repository = MockInvoicesRepository();

    when(
      () => repository.getInvoices(
        query: any(named: 'query'),
        status: any(named: 'status'),
        fromInclusive: any(named: 'fromInclusive'),
        toExclusive: any(named: 'toExclusive'),
      ),
    ).thenAnswer((_) async => [invoice]);

    when(() => repository.getInvoiceById(11))
        .thenAnswer((_) async => invoice);

    when(() => repository.getInvoiceById(22))
        .thenAnswer((_) async => otherInvoice);

    when(
      () => repository.createInvoiceFromCart(
        7,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => invoice);

    when(() => repository.approveInvoice(11))
        .thenAnswer((_) async => approved);

    when(() => repository.cancelInvoice(11))
        .thenAnswer((_) async => cancelled);

    cubit = InvoicesCubit(repository);
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  void stubList(Future<List<InvoiceModel>> Function() operation) {
    when(
      () => repository.getInvoices(
        query: any(named: 'query'),
        status: any(named: 'status'),
        fromInclusive: any(named: 'fromInclusive'),
        toExclusive: any(named: 'toExclusive'),
      ),
    ).thenAnswer((_) => operation());
  }

  void verifyListCall({
    String query = '',
    InvoiceStatus? status,
    DateTime? from,
    DateTime? to,
    int count = 1,
  }) {
    verify(
      () => repository.getInvoices(
        query: query,
        status: status,
        fromInclusive: from,
        toExclusive: to,
      ),
    ).called(count);
  }

  void verifyNoListCall() {
    verifyNever(
      () => repository.getInvoices(
        query: any(named: 'query'),
        status: any(named: 'status'),
        fromInclusive: any(named: 'fromInclusive'),
        toExclusive: any(named: 'toExclusive'),
      ),
    );
  }

  group('InvoicesCubit - List loading', () {
    test('starts with initial state', () {
      expect(cubit.state, const InvoicesState());
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.hasFilters, isFalse);
    });

    test('initializes invoice list with loading and success states', () async {
      final states = expectLater(
        cubit.stream.map((state) => state.listStatus),
        emitsInOrder([
          InvoicesStatus.loading,
          InvoicesStatus.success,
        ]),
      );

      await cubit.initialize();
      await states;

      expect(cubit.state.invoices, [invoice]);
      expect(cubit.state.isRefreshing, isFalse);
      expect(cubit.state.listFailure, isNull);
      verifyListCall();
    });

    test('returns successful empty list', () async {
      stubList(() async => []);

      await cubit.loadInvoices();

      expect(cubit.state.listStatus, InvoicesStatus.success);
      expect(cubit.state.invoices, isEmpty);
      expect(cubit.state.listFailure, isNull);
    });

    test('maps API list failure and retries successfully', () async {
      stubList(() async {
        throw const ApiException(type: ApiErrorType.connection);
      });

      await cubit.loadInvoices();

      expect(cubit.state.listStatus, InvoicesStatus.failure);
      expect(
        cubit.state.listFailure,
        const InvoiceFailure(apiErrorType: ApiErrorType.connection),
      );
      expect(cubit.state.isRefreshing, isFalse);

      stubList(() async => [invoice]);
      await cubit.loadInvoices();

      expect(cubit.state.listStatus, InvoicesStatus.success);
      expect(cubit.state.listFailure, isNull);
      expect(cubit.state.invoices, [invoice]);
    });

    test('maps invalid argument into validation failure', () async {
      stubList(() async {
        throw ArgumentError('Invalid range');
      });

      await cubit.loadInvoices();

      expect(cubit.state.listStatus, InvoicesStatus.failure);
      expect(
        cubit.state.listFailure,
        const InvoiceFailure(apiErrorType: ApiErrorType.validation),
      );
    });

    test('keeps existing invoices while refreshing', () async {
      await cubit.initialize();

      final pending = Completer<List<InvoiceModel>>();
      stubList(() => pending.future);

      final request = cubit.refreshInvoices();

      expect(cubit.state.isLoading, isTrue);
      expect(cubit.state.isRefreshing, isTrue);
      expect(cubit.state.invoices, [invoice]);

      pending.complete([approved]);
      await request;

      expect(cubit.state.listStatus, InvoicesStatus.success);
      expect(cubit.state.invoices, [approved]);
      expect(cubit.state.isRefreshing, isFalse);
    });

    test('retains previous invoices after refresh failure', () async {
      await cubit.initialize();

      stubList(() async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.refreshInvoices();

      expect(cubit.state.listStatus, InvoicesStatus.failure);
      expect(cubit.state.invoices, [invoice]);
      expect(cubit.state.isRefreshing, isFalse);
      expect(
        cubit.state.listFailure,
        const InvoiceFailure(apiErrorType: ApiErrorType.timeout),
      );
    });

    test('ordinary load clears previous invoices while loading', () async {
      await cubit.initialize();

      final pending = Completer<List<InvoiceModel>>();
      stubList(() => pending.future);

      final request = cubit.loadInvoices();

      expect(cubit.state.listStatus, InvoicesStatus.loading);
      expect(cubit.state.invoices, isEmpty);
      expect(cubit.state.isRefreshing, isFalse);

      pending.complete([otherInvoice]);
      await request;

      expect(cubit.state.invoices, [otherInvoice]);
    });

    test('refresh with no existing invoices does not set refreshing flag',
        () async {
      stubList(() async => []);
      await cubit.initialize();

      final pending = Completer<List<InvoiceModel>>();
      stubList(() => pending.future);

      final request = cubit.refreshInvoices();

      expect(cubit.state.isLoading, isTrue);
      expect(cubit.state.isRefreshing, isFalse);

      pending.complete([invoice]);
      await request;

      expect(cubit.state.invoices, [invoice]);
    });

    test('ignores outdated successful list response', () async {
      final first = Completer<List<InvoiceModel>>();
      final second = Completer<List<InvoiceModel>>();

      stubList(() => first.future);
      final oldRequest = cubit.loadInvoices();

      stubList(() => second.future);
      final newRequest = cubit.loadInvoices();

      second.complete([otherInvoice]);
      await newRequest;

      first.complete([invoice]);
      await oldRequest;

      expect(cubit.state.invoices, [otherInvoice]);
      expect(cubit.state.listStatus, InvoicesStatus.success);
    });

    test('ignores outdated failed list response', () async {
      final first = Completer<List<InvoiceModel>>();
      stubList(() => first.future);
      final oldRequest = cubit.loadInvoices();

      stubList(() async => [otherInvoice]);
      await cubit.loadInvoices();

      first.completeError(
        const ApiException(type: ApiErrorType.connection),
      );

      await oldRequest;

      expect(cubit.state.listStatus, InvoicesStatus.success);
      expect(cubit.state.invoices, [otherInvoice]);
      expect(cubit.state.listFailure, isNull);
    });

    test('ignores late list response after close', () async {
      final pending = Completer<List<InvoiceModel>>();
      stubList(() => pending.future);

      final request = cubit.loadInvoices();
      await cubit.close();

      pending.complete([invoice]);
      await request;

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.listStatus, InvoicesStatus.loading);
    });
  });

  group('InvoicesCubit - Search and filters', () {
    test('trims search text and debounces rapid changes', () async {
      final settled = cubit.stream.firstWhere(
        (state) =>
            state.query == 'Ahmed' &&
            state.listStatus == InvoicesStatus.success,
      );

      cubit.setQuery('A');
      cubit.setQuery('Ah');
      cubit.setQuery('  Ahmed  ');
      cubit.setQuery('Ahmed');

      expect(cubit.state.query, 'Ahmed');
      expect(cubit.state.listStatus, InvoicesStatus.loading);
      expect(cubit.state.invoices, isEmpty);

      // No network request until the debounce timer fires.
      verifyNoListCall();

      await settled.timeout(const Duration(seconds: 5));

      expect(cubit.state.invoices, [invoice]);
      verifyListCall(query: 'Ahmed');
      verifyNoMoreInteractions(repository);
    });

    test('invalidates previous list request immediately on search change',
        () async {
      final pending = Completer<List<InvoiceModel>>();
      stubList(() => pending.future);

      final request = cubit.loadInvoices();
      cubit.setQuery('Ahmed');

      pending.complete([invoice]);
      await request;

      expect(cubit.state.query, 'Ahmed');
      expect(cubit.state.listStatus, InvoicesStatus.loading);
      expect(cubit.state.invoices, isEmpty);

      // Cancel the outstanding debounce by explicitly reloading.
      stubList(() async => [otherInvoice]);
      await cubit.loadInvoices();

      expect(cubit.state.invoices, [otherInvoice]);
      verifyListCall(query: 'Ahmed');
    });

    test('ignores identical normalized query', () async {
      await cubit.initialize();
      verifyListCall();

      final previous = cubit.state;
      cubit.setQuery('   ');

      expect(cubit.state, same(previous));
      verifyNoMoreInteractions(repository);
    });

    test('filters by invoice status and ignores same status', () async {
      await cubit.setStatusFilter(InvoiceStatus.approved);

      expect(cubit.state.statusFilter, InvoiceStatus.approved);
      expect(cubit.state.hasFilters, isTrue);
      expect(cubit.state.listStatus, InvoicesStatus.success);

      verifyListCall(status: InvoiceStatus.approved);

      await cubit.setStatusFilter(InvoiceStatus.approved);

      verifyNoMoreInteractions(repository);
    });

    test('clears status filter and reloads all invoices', () async {
      await cubit.setStatusFilter(InvoiceStatus.cancelled);
      verifyListCall(status: InvoiceStatus.cancelled);

      await cubit.setStatusFilter(null);

      expect(cubit.state.statusFilter, isNull);
      expect(cubit.state.hasFilters, isFalse);
      verifyListCall();
    });

    test('forwards inclusive start and exclusive end dates', () async {
      await cubit.setDateRange(
        fromInclusive: start,
        toExclusive: end,
      );

      expect(cubit.state.fromInclusive, start);
      expect(cubit.state.toExclusive, end);
      expect(cubit.state.hasFilters, isTrue);
      verifyListCall(from: start, to: end);
    });

    test('supports one-sided date range and clearing dates', () async {
      await cubit.setDateRange(fromInclusive: start);

      expect(cubit.state.fromInclusive, start);
      expect(cubit.state.toExclusive, isNull);
      verifyListCall(from: start);

      await cubit.setDateRange(toExclusive: end);

      expect(cubit.state.fromInclusive, isNull);
      expect(cubit.state.toExclusive, end);
      verifyListCall(to: end);

      await cubit.setDateRange();

      expect(cubit.state.fromInclusive, isNull);
      expect(cubit.state.toExclusive, isNull);
      expect(cubit.state.hasFilters, isFalse);
      verifyListCall();
    });

    test('rejects equal or reversed date range without loading', () async {
      await expectLater(
        cubit.setDateRange(fromInclusive: end, toExclusive: start),
        throwsArgumentError,
      );

      await expectLater(
        cubit.setDateRange(fromInclusive: start, toExclusive: start),
        throwsArgumentError,
      );

      expect(cubit.state, const InvoicesState());
      verifyNoListCall();
    });

    test('clears search, status and dates together', () async {
      cubit.setQuery('Ahmed');

      await cubit.setStatusFilter(InvoiceStatus.approved);
      verifyListCall(query: 'Ahmed', status: InvoiceStatus.approved);

      await cubit.setDateRange(
        fromInclusive: start,
        toExclusive: end,
      );
      verifyListCall(
        query: 'Ahmed',
        status: InvoiceStatus.approved,
        from: start,
        to: end,
      );

      await cubit.clearFilters();

      expect(cubit.state.query, '');
      expect(cubit.state.statusFilter, isNull);
      expect(cubit.state.fromInclusive, isNull);
      expect(cubit.state.toExclusive, isNull);
      expect(cubit.state.hasFilters, isFalse);

      verifyListCall();
      verifyNoMoreInteractions(repository);
    });

    test('closing cubit cancels pending search timer', () async {
      cubit.setQuery('Ahmed');

      await cubit.close();

      // Wait beyond the configured 350 ms delay.
      await Future<void>.delayed(const Duration(milliseconds: 400));

      expect(cubit.isClosed, isTrue);
      verifyNoListCall();
    });
  });

  group('InvoicesCubit - Details', () {
    test('loads selected invoice details', () async {
      final states = expectLater(
        cubit.stream.map((state) => state.detailsStatus),
        emitsInOrder([
          InvoicesStatus.loading,
          InvoicesStatus.success,
        ]),
      );

      await cubit.loadInvoiceDetails(11);
      await states;

      expect(cubit.state.selectedInvoice, invoice);
      expect(cubit.state.detailsFailure, isNull);
      expect(cubit.state.listStatus, InvoicesStatus.initial);

      verify(() => repository.getInvoiceById(11)).called(1);
    });

    test('clears old selected invoice while loading another', () async {
      await cubit.loadInvoiceDetails(11);

      final pending = Completer<InvoiceModel>();

      when(() => repository.getInvoiceById(22))
          .thenAnswer((_) => pending.future);

      final request = cubit.loadInvoiceDetails(22);

      expect(cubit.state.isLoadingDetails, isTrue);
      expect(cubit.state.selectedInvoice, isNull);

      pending.complete(otherInvoice);
      await request;

      expect(cubit.state.selectedInvoice, otherInvoice);
    });

    test('maps DAO details failure and clears error on retry', () async {
      when(() => repository.getInvoiceById(11))
          .thenAnswer((_) async {
        throw const InvoiceDaoException(InvoiceDaoError.invoiceNotFound);
      });

      await cubit.loadInvoiceDetails(11);

      expect(cubit.state.detailsStatus, InvoicesStatus.failure);
      expect(cubit.state.selectedInvoice, isNull);
      expect(
        cubit.state.detailsFailure,
        const InvoiceFailure(daoError: InvoiceDaoError.invoiceNotFound),
      );

      when(() => repository.getInvoiceById(11))
          .thenAnswer((_) async => invoice);

      await cubit.refreshDetails();

      expect(cubit.state.detailsStatus, InvoicesStatus.success);
      expect(cubit.state.detailsFailure, isNull);
      expect(cubit.state.selectedInvoice, invoice);
    });

    test('refreshes previously requested invoice ID', () async {
      await cubit.loadInvoiceDetails(11);

      when(() => repository.getInvoiceById(11))
          .thenAnswer((_) async => approved);

      await cubit.refreshDetails();

      expect(cubit.state.selectedInvoice, approved);
      verify(() => repository.getInvoiceById(11)).called(2);
    });

    test('ignores details refresh before selecting invoice', () async {
      await cubit.refreshDetails();

      expect(cubit.state, const InvoicesState());
      verifyZeroInteractions(repository);
    });

    test('ignores outdated invoice details response', () async {
      final pending = Completer<InvoiceModel>();

      when(() => repository.getInvoiceById(11))
          .thenAnswer((_) => pending.future);

      final oldRequest = cubit.loadInvoiceDetails(11);

      await cubit.loadInvoiceDetails(22);

      pending.complete(invoice);
      await oldRequest;

      expect(cubit.state.selectedInvoice, otherInvoice);
      expect(cubit.state.detailsStatus, InvoicesStatus.success);
    });

    test('ignores outdated invoice details error', () async {
      final pending = Completer<InvoiceModel>();

      when(() => repository.getInvoiceById(11))
          .thenAnswer((_) => pending.future);

      final oldRequest = cubit.loadInvoiceDetails(11);

      await cubit.loadInvoiceDetails(22);

      pending.completeError(
        const InvoiceDaoException(InvoiceDaoError.invoiceNotFound),
      );

      await oldRequest;

      expect(cubit.state.selectedInvoice, otherInvoice);
      expect(cubit.state.detailsStatus, InvoicesStatus.success);
      expect(cubit.state.detailsFailure, isNull);
    });

    test('ignores late details failure after close', () async {
      final pending = Completer<InvoiceModel>();

      when(() => repository.getInvoiceById(11))
          .thenAnswer((_) => pending.future);

      final request = cubit.loadInvoiceDetails(11);
      await cubit.close();

      pending.completeError(
        const ApiException(type: ApiErrorType.connection),
      );

      await request;

      expect(cubit.isClosed, isTrue);
      expect(cubit.state.detailsStatus, InvoicesStatus.loading);
    });
  });

  group('InvoicesCubit - Actions', () {
    test('creates invoice and exposes target and result', () async {
      final pending = Completer<InvoiceModel>();

      when(
        () => repository.createInvoiceFromCart(
          7,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) => pending.future);

      final request = cubit.createInvoiceFromCart(7);

      expect(cubit.state.isBusy, isTrue);
      expect(cubit.state.isCreating, isTrue);
      expect(cubit.state.action, InvoiceAction.create);
      expect(cubit.state.actionTargetId, 7);
      expect(cubit.state.actionInvoice, isNull);

      pending.complete(invoice);

      expect(await request, same(invoice));
      expect(cubit.state.actionStatus, InvoiceActionStatus.success);
      expect(cubit.state.actionInvoice, invoice);
      expect(cubit.state.actionFailure, isNull);
      expect(cubit.state.isBusy, isFalse);

      // No list refresh when the list has never been loaded.
      verifyNoListCall();
    });

    test('approves selected invoice and updates details', () async {
      await cubit.loadInvoiceDetails(11);

      final pending = Completer<InvoiceModel>();

      when(() => repository.approveInvoice(11))
          .thenAnswer((_) => pending.future);

      final request = cubit.approveInvoice(11);

      expect(cubit.state.isApproving, isTrue);
      expect(cubit.state.actionTargetId, 11);

      pending.complete(approved);

      expect(await request, same(approved));
      expect(cubit.state.actionStatus, InvoiceActionStatus.success);
      expect(cubit.state.actionInvoice, approved);
      expect(cubit.state.selectedInvoice, approved);
      expect(cubit.state.detailsStatus, InvoicesStatus.success);
      expect(cubit.state.isApproving, isFalse);
    });

    test('cancels selected invoice and updates details', () async {
      await cubit.loadInvoiceDetails(11);

      final pending = Completer<InvoiceModel>();

      when(() => repository.cancelInvoice(11))
          .thenAnswer((_) => pending.future);

      final request = cubit.cancelInvoice(11);

      expect(cubit.state.isCancelling, isTrue);

      pending.complete(cancelled);

      expect(await request, same(cancelled));
      expect(cubit.state.action, InvoiceAction.cancel);
      expect(cubit.state.actionInvoice, cancelled);
      expect(cubit.state.selectedInvoice, cancelled);
      expect(cubit.state.actionStatus, InvoiceActionStatus.success);
    });

    test('action on another invoice preserves selected details', () async {
      await cubit.loadInvoiceDetails(22);

      expect(await cubit.approveInvoice(11), same(approved));

      expect(cubit.state.selectedInvoice, otherInvoice);
      expect(cubit.state.actionInvoice, approved);
      expect(cubit.state.detailsStatus, InvoicesStatus.success);
    });

    test('successful action invalidates pending details request', () async {
      final pending = Completer<InvoiceModel>();

      when(() => repository.getInvoiceById(11))
          .thenAnswer((_) => pending.future);

      final details = cubit.loadInvoiceDetails(11);

      expect(await cubit.approveInvoice(11), same(approved));

      pending.complete(invoice);
      await details;

      expect(cubit.state.selectedInvoice, approved);
      expect(cubit.state.detailsStatus, InvoicesStatus.success);
    });

    test('refreshes loaded list with current filters after successful action',
        () async {
      await cubit.setStatusFilter(InvoiceStatus.approved);
      await cubit.setDateRange(fromInclusive: start, toExclusive: end);

      final pending = Completer<List<InvoiceModel>>();
      stubList(() => pending.future);

      final refreshed = cubit.stream.firstWhere(
        (state) =>
            state.actionStatus == InvoiceActionStatus.success &&
            state.listStatus == InvoicesStatus.success &&
            state.invoices.length == 1 &&
            state.invoices.single == approved &&
            !state.isRefreshing,
      );

      expect(await cubit.approveInvoice(11), same(approved));

      expect(cubit.state.actionInvoice, approved);
      expect(cubit.state.isRefreshing, isTrue);
      expect(cubit.state.invoices, [invoice]);

      pending.complete([approved]);

      await refreshed.timeout(const Duration(seconds: 5));

      expect(cubit.state.invoices, [approved]);
      expect(cubit.state.statusFilter, InvoiceStatus.approved);
      expect(cubit.state.isRefreshing, isFalse);

      verifyListCall(
        status: InvoiceStatus.approved,
        from: start,
        to: end,
        count: 2,
      );
    });

    test('blocks concurrent actions and clearing while busy', () async {
      final pending = Completer<InvoiceModel>();

      when(
        () => repository.createInvoiceFromCart(
          7,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) => pending.future);

      final request = cubit.createInvoiceFromCart(7);

      expect(await cubit.createInvoiceFromCart(7), isNull);
      expect(await cubit.approveInvoice(11), isNull);
      expect(await cubit.cancelInvoice(11), isNull);

      cubit.clearAction();

      expect(cubit.state.isCreating, isTrue);
      expect(cubit.state.actionTargetId, 7);

      verifyNever(() => repository.approveInvoice(11));
      verifyNever(() => repository.cancelInvoice(11));

      pending.complete(invoice);
      expect(await request, same(invoice));

      verify(
        () => repository.createInvoiceFromCart(
          7,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('maps duplicate invoice failure and clears action', () async {
      when(
        () => repository.createInvoiceFromCart(
          7,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        throw const InvoiceDaoException(InvoiceDaoError.alreadyInvoiced);
      });

      expect(await cubit.createInvoiceFromCart(7), isNull);

      expect(cubit.state.actionStatus, InvoiceActionStatus.failure);
      expect(
        cubit.state.actionFailure,
        const InvoiceFailure(daoError: InvoiceDaoError.alreadyInvoiced),
      );
      expect(cubit.state.actionInvoice, isNull);

      cubit.clearAction();

      expect(cubit.state.actionStatus, InvoiceActionStatus.idle);
      expect(cubit.state.action, isNull);
      expect(cubit.state.actionTargetId, isNull);
      expect(cubit.state.actionFailure, isNull);
      expect(cubit.state.actionInvoice, isNull);
    });

    test('maps generation error and preserves validation issues', () async {
      when(
        () => repository.createInvoiceFromCart(
          7,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        throw InvoiceGenerationException(
          InvoiceGenerationError.invalidCart,
          issues: [
            CartValidationIssue.insufficientStock,
            CartValidationIssue.customerRequired,
          ],
        );
      });

      expect(await cubit.createInvoiceFromCart(7), isNull);

      expect(
        cubit.state.actionFailure,
        const InvoiceFailure(
          generationError: InvoiceGenerationError.invalidCart,
          validationIssues: [
            CartValidationIssue.insufficientStock,
            CartValidationIssue.customerRequired,
          ],
        ),
      );
      expect(cubit.state.actionStatus, InvoiceActionStatus.failure);
    });

    test('maps Dio action failure', () async {
      when(() => repository.approveInvoice(11))
          .thenAnswer((_) async {
        throw DioException(
          requestOptions: RequestOptions(path: '/test'),
          type: DioExceptionType.connectionError,
        );
      });

      expect(await cubit.approveInvoice(11), isNull);

      expect(
        cubit.state.actionFailure,
        const InvoiceFailure(apiErrorType: ApiErrorType.connection),
      );
      expect(cubit.state.actionStatus, InvoiceActionStatus.failure);
    });

    test('maps unexpected action error', () async {
      when(() => repository.cancelInvoice(11))
          .thenAnswer((_) async {
        throw StateError('Unexpected error');
      });

      expect(await cubit.cancelInvoice(11), isNull);

      expect(
        cubit.state.actionFailure,
        const InvoiceFailure(apiErrorType: ApiErrorType.unknown),
      );
    });

    test('clears previous failure on retry and succeeds', () async {
      when(() => repository.approveInvoice(11))
          .thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      expect(await cubit.approveInvoice(11), isNull);
      expect(cubit.state.actionStatus, InvoiceActionStatus.failure);

      when(() => repository.approveInvoice(11))
          .thenAnswer((_) async => approved);

      expect(await cubit.approveInvoice(11), same(approved));

      expect(cubit.state.actionStatus, InvoiceActionStatus.success);
      expect(cubit.state.actionFailure, isNull);
      expect(cubit.state.actionInvoice, approved);
    });

    test('clears successful action without clearing selected invoice',
        () async {
      await cubit.loadInvoiceDetails(11);
      await cubit.approveInvoice(11);

      cubit.clearAction();

      expect(cubit.state.actionStatus, InvoiceActionStatus.idle);
      expect(cubit.state.action, isNull);
      expect(cubit.state.actionTargetId, isNull);
      expect(cubit.state.actionInvoice, isNull);
      expect(cubit.state.selectedInvoice, approved);
    });

    test('closing cancels create request and ignores late success', () async {
      final pending = Completer<InvoiceModel>();
      late CancelToken token;

      when(
        () => repository.createInvoiceFromCart(
          7,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.createInvoiceFromCart(7);

      await cubit.close();

      expect(token.isCancelled, isTrue);

      pending.complete(invoice);

      // The repository may have committed before cancellation;
      // the returned invoice is preserved, but no state is emitted.
      expect(await request, same(invoice));
      expect(cubit.state.actionStatus, InvoiceActionStatus.loading);
      expect(cubit.isClosed, isTrue);
    });

    test('closing cancels create request and ignores late error', () async {
      final pending = Completer<InvoiceModel>();
      late CancelToken token;

      when(
        () => repository.createInvoiceFromCart(
          7,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.createInvoiceFromCart(7);

      await cubit.close();

      expect(token.isCancelled, isTrue);

      pending.completeError(
        const ApiException(type: ApiErrorType.cancelled),
      );

      expect(await request, isNull);
      expect(cubit.isClosed, isTrue);
    });

    test('does not start operations after close', () async {
      await cubit.close();

      await cubit.loadInvoices();
      await cubit.refreshInvoices();
      cubit.setQuery('Ahmed');
      await cubit.setStatusFilter(InvoiceStatus.approved);
      await cubit.setDateRange(fromInclusive: start);
      await cubit.clearFilters();
      await cubit.loadInvoiceDetails(11);
      await cubit.refreshDetails();

      expect(await cubit.createInvoiceFromCart(7), isNull);
      expect(await cubit.approveInvoice(11), isNull);
      expect(await cubit.cancelInvoice(11), isNull);

      cubit.clearAction();

      expect(cubit.state, const InvoicesState());
      verifyZeroInteractions(repository);
    });
  });

  group('InvoicesState - State helpers', () {
    test('computes action and filter flags', () {
      const initial = InvoicesState();

      final creating = initial.copyWith(
        actionStatus: InvoiceActionStatus.loading,
        action: InvoiceAction.create,
        query: 'Ahmed',
      );

      expect(creating.isBusy, isTrue);
      expect(creating.isCreating, isTrue);
      expect(creating.isApproving, isFalse);
      expect(creating.isCancelling, isFalse);
      expect(creating.hasFilters, isTrue);

      final approving = creating.copyWith(action: InvoiceAction.approve);
      expect(approving.isApproving, isTrue);
      expect(approving.isCreating, isFalse);

      final cancelling = creating.copyWith(action: InvoiceAction.cancel);
      expect(cancelling.isCancelling, isTrue);
    });

    test('copyWith protects invoice list from external mutation', () {
      final list = [invoice];

      final state = const InvoicesState().copyWith(invoices: list);

      list.clear();

      expect(state.invoices, [invoice]);
      expect(() => state.invoices.clear(), throwsUnsupportedError);
    });

    test('copyWith clears filters, errors and selected invoice', () {
      final current = InvoicesState(
        invoices: [invoice],
        selectedInvoice: invoice,
        actionInvoice: invoice,
        action: InvoiceAction.create,
        actionTargetId: 7,
        actionStatus: InvoiceActionStatus.success,
        query: 'Ahmed',
        statusFilter: InvoiceStatus.approved,
        fromInclusive: start,
        toExclusive: end,
        listFailure: const InvoiceFailure(apiErrorType: ApiErrorType.timeout),
        detailsFailure: const InvoiceFailure(
          daoError: InvoiceDaoError.invoiceNotFound,
        ),
        actionFailure: const InvoiceFailure(
          generationError: InvoiceGenerationError.invalidCart,
        ),
      );

      final cleared = current.copyWith(
        query: '',
        clearSelectedInvoice: true,
        clearStatusFilter: true,
        clearFromDate: true,
        clearToDate: true,
        clearListFailure: true,
        clearDetailsFailure: true,
        clearAction: true,
      );

      expect(cleared.hasFilters, isFalse);
      expect(cleared.selectedInvoice, isNull);
      expect(cleared.actionInvoice, isNull);
      expect(cleared.action, isNull);
      expect(cleared.actionTargetId, isNull);
      expect(cleared.actionStatus, InvoiceActionStatus.idle);
      expect(cleared.listFailure, isNull);
      expect(cleared.detailsFailure, isNull);
      expect(cleared.actionFailure, isNull);
      expect(cleared.invoices, [invoice]);
    });
  });
}
