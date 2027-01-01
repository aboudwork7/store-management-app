import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/errors/exceptions.dart';

import '../../data/dao/invoice_dao.dart';
import '../../data/models/invoice_model.dart';
import '../../data/repositories/invoices_repository.dart';

import '../../domain/invoice_generator.dart';

import 'invoices_state.dart';

class InvoicesCubit extends Cubit<InvoicesState> {
  final InvoicesRepository _repository;

  Timer? _searchDebounce;

  CancelToken? _actionCancelToken;

  int _listRequestId = 0;

  int _detailsRequestId = 0;

  int? _currentDetailsId;

  InvoicesCubit(this._repository)
      : super(const InvoicesState());

  // Initialization

  Future<void> initialize() {
    return loadInvoices();
  }

  // Load invoice list

  Future<void> loadInvoices({
    bool keepExisting = false,
  }) async {
    if (isClosed) return;

    _searchDebounce?.cancel();
    _searchDebounce = null;

    final requestId = ++_listRequestId;

    emit(
      state.copyWith(
        listStatus: InvoicesStatus.loading,

        invoices: keepExisting
            ? state.invoices
            : const [],

        isRefreshing:
            keepExisting && state.invoices.isNotEmpty,

        clearListFailure: true,
      ),
    );

    try {
      final invoices = await _repository.getInvoices(
        query: state.query,

        status: state.statusFilter,

        fromInclusive: state.fromInclusive,

        toExclusive: state.toExclusive,
      );

      if (isClosed || requestId != _listRequestId) {
        return;
      }

      emit(
        state.copyWith(
          listStatus: InvoicesStatus.success,

          invoices: invoices,

          isRefreshing: false,

          clearListFailure: true,
        ),
      );
    } catch (error) {
      if (isClosed || requestId != _listRequestId) {
        return;
      }

      emit(
        state.copyWith(
          listStatus: InvoicesStatus.failure,

          listFailure: _mapError(error),

          isRefreshing: false,
        ),
      );
    }
  }

  // Refresh invoices

  Future<void> refreshInvoices() {
    return loadInvoices(
      keepExisting: true,
    );
  }

  // Search invoices

  void setQuery(String value) {
    if (isClosed) return;

    final query = value.trim();

    if (query == state.query) return;

    _searchDebounce?.cancel();

    _listRequestId++;

    emit(
      state.copyWith(
        query: query,

        invoices: const [],

        listStatus: InvoicesStatus.loading,

        isRefreshing: false,

        clearListFailure: true,
      ),
    );

    _searchDebounce = Timer(
      const Duration(milliseconds: 350),

      () {
        unawaited(loadInvoices());
      },
    );
  }

  // Filter by invoice status

  Future<void> setStatusFilter(
    InvoiceStatus? status,
  ) async {
    if (isClosed || status == state.statusFilter) {
      return;
    }

    emit(
      state.copyWith(
        statusFilter: status,

        clearStatusFilter: status == null,
      ),
    );

    await loadInvoices();
  }

  // Filter by date range

  Future<void> setDateRange({
    DateTime? fromInclusive,

    DateTime? toExclusive,
  }) async {
    if (isClosed) return;

    if (fromInclusive != null &&
        toExclusive != null &&
        !fromInclusive.isBefore(toExclusive)) {
      throw ArgumentError('Invalid date range');
    }

    emit(
      state.copyWith(
        fromInclusive: fromInclusive,

        toExclusive: toExclusive,

        clearFromDate: fromInclusive == null,

        clearToDate: toExclusive == null,
      ),
    );

    await loadInvoices();
  }

  // Clear filters

  Future<void> clearFilters() async {
    if (isClosed) return;

    emit(
      state.copyWith(
        query: '',

        clearStatusFilter: true,

        clearFromDate: true,

        clearToDate: true,
      ),
    );

    await loadInvoices();
  }

  // Load invoice details

  Future<void> loadInvoiceDetails(
    int invoiceId,
  ) async {
    if (isClosed) return;

    _currentDetailsId = invoiceId;

    final requestId = ++_detailsRequestId;

    emit(
      state.copyWith(
        detailsStatus: InvoicesStatus.loading,

        clearSelectedInvoice: true,

        clearDetailsFailure: true,
      ),
    );

    try {
      final invoice =
          await _repository.getInvoiceById(invoiceId);

      if (isClosed ||
          requestId != _detailsRequestId) {
        return;
      }

      emit(
        state.copyWith(
          detailsStatus: InvoicesStatus.success,

          selectedInvoice: invoice,

          clearDetailsFailure: true,
        ),
      );
    } catch (error) {
      if (isClosed ||
          requestId != _detailsRequestId) {
        return;
      }

      emit(
        state.copyWith(
          detailsStatus: InvoicesStatus.failure,

          detailsFailure: _mapError(error),
        ),
      );
    }
  }

  // Refresh details

  Future<void> refreshDetails() async {
    final invoiceId = _currentDetailsId;

    if (invoiceId == null || isClosed) return;

    await loadInvoiceDetails(invoiceId);
  }

  // Create invoice

  Future<InvoiceModel?> createInvoiceFromCart(
    int cartId,
  ) {
    return _runAction(
      action: InvoiceAction.create,

      targetId: cartId,

      execute: (token) {
        return _repository.createInvoiceFromCart(
          cartId,

          cancelToken: token,
        );
      },
    );
  }

  // Approve invoice

  Future<InvoiceModel?> approveInvoice(
    int invoiceId,
  ) {
    return _runAction(
      action: InvoiceAction.approve,

      targetId: invoiceId,

      execute: (_) {
        return _repository.approveInvoice(
          invoiceId,
        );
      },
    );
  }

  // Cancel invoice

  Future<InvoiceModel?> cancelInvoice(
    int invoiceId,
  ) {
    return _runAction(
      action: InvoiceAction.cancel,

      targetId: invoiceId,

      execute: (_) {
        return _repository.cancelInvoice(
          invoiceId,
        );
      },
    );
  }

  // Execute invoice action

  Future<InvoiceModel?> _runAction({
    required InvoiceAction action,

    required int targetId,

    required Future<InvoiceModel> Function(
      CancelToken token,
    ) execute,
  }) async {
    if (isClosed || state.isBusy) {
      return null;
    }

    final token = CancelToken();

    _actionCancelToken = token;

    emit(
      state.copyWith(
        action: action,

        actionTargetId: targetId,

        actionStatus: InvoiceActionStatus.loading,

        clearActionFailure: true,

        clearActionInvoice: true,
      ),
    );

    try {
      final invoice = await execute(token);

      if (isClosed || token.isCancelled) {
        return invoice;
      }

      final updateDetails =
          invoice.id != null &&
          _currentDetailsId == invoice.id;

      if (updateDetails) {
        _detailsRequestId++;
      }

      emit(
        state.copyWith(
          actionStatus:
              InvoiceActionStatus.success,

          actionInvoice: invoice,

          selectedInvoice:
              updateDetails ? invoice : null,

          detailsStatus: updateDetails
              ? InvoicesStatus.success
              : state.detailsStatus,

          clearDetailsFailure: updateDetails,

          clearActionFailure: true,
        ),
      );

      // Refresh list using current filters

      if (state.listStatus != InvoicesStatus.initial) {
        unawaited(
          loadInvoices(
            keepExisting: true,
          ),
        );
      }

      return invoice;
    } catch (error) {
      if (isClosed || token.isCancelled) {
        return null;
      }

      emit(
        state.copyWith(
          actionStatus:
              InvoiceActionStatus.failure,

          actionFailure: _mapError(error),
        ),
      );

      return null;
    } finally {
      if (identical(_actionCancelToken, token)) {
        _actionCancelToken = null;
      }
    }
  }

  // Clear action status

  void clearAction() {
    if (isClosed || state.isBusy) return;

    emit(
      state.copyWith(
        clearAction: true,
      ),
    );
  }

  // Map errors

  InvoiceFailure _mapError(Object error) {
    if (error is InvoiceDaoException) {
      return InvoiceFailure(
        daoError: error.type,
      );
    }

    if (error is InvoiceGenerationException) {
      return InvoiceFailure(
        generationError: error.type,

        validationIssues: error.issues,
      );
    }

    if (error is ApiException) {
      return InvoiceFailure(
        apiErrorType: error.type,
      );
    }

    if (error is DioException) {
      return InvoiceFailure(
        apiErrorType:
            ApiException.fromDioException(error).type,
      );
    }

    if (error is ArgumentError) {
      return const InvoiceFailure(
        apiErrorType: ApiErrorType.validation,
      );
    }

    return const InvoiceFailure(
      apiErrorType: ApiErrorType.unknown,
    );
  }

  // Dispose resources

  @override
  Future<void> close() {
    _listRequestId++;

    _detailsRequestId++;

    _searchDebounce?.cancel();

    _actionCancelToken?.cancel();

    return super.close();
  }
}