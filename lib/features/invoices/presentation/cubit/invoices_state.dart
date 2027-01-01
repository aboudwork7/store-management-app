import 'package:equatable/equatable.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/carts/domain/cart_validator.dart';

import '../../data/dao/invoice_dao.dart';
import '../../data/models/invoice_model.dart';
import '../../domain/invoice_generator.dart';

enum InvoicesStatus {
  initial,
  loading,
  success,
  failure,
}

enum InvoiceActionStatus {
  idle,
  loading,
  success,
  failure,
}

enum InvoiceAction {
  create,
  approve,
  cancel,
}

// Invoice errors

class InvoiceFailure extends Equatable {
  final ApiErrorType? apiErrorType;

  final InvoiceDaoError? daoError;

  final InvoiceGenerationError? generationError;

  final List<CartValidationIssue> validationIssues;

  const InvoiceFailure({
    this.apiErrorType,
    this.daoError,
    this.generationError,
    this.validationIssues = const [],
  });

  @override
  List<Object?> get props => [
    apiErrorType,
    daoError,
    generationError,
    validationIssues,
  ];
}

// Main invoices state

class InvoicesState extends Equatable {
  final InvoicesStatus listStatus;

  final InvoicesStatus detailsStatus;

  final InvoiceActionStatus actionStatus;

  final List<InvoiceModel> invoices;

  final InvoiceModel? selectedInvoice;

  final InvoiceModel? actionInvoice;

  final InvoiceAction? action;

  final int? actionTargetId;

  // Filters

  final String query;

  final InvoiceStatus? statusFilter;

  final DateTime? fromInclusive;

  final DateTime? toExclusive;

  // Errors

  final InvoiceFailure? listFailure;

  final InvoiceFailure? detailsFailure;

  final InvoiceFailure? actionFailure;

  final bool isRefreshing;

  const InvoicesState({
    this.listStatus = InvoicesStatus.initial,

    this.detailsStatus = InvoicesStatus.initial,

    this.actionStatus = InvoiceActionStatus.idle,

    this.invoices = const [],

    this.selectedInvoice,

    this.actionInvoice,

    this.action,

    this.actionTargetId,

    this.query = '',

    this.statusFilter,

    this.fromInclusive,

    this.toExclusive,

    this.listFailure,

    this.detailsFailure,

    this.actionFailure,

    this.isRefreshing = false,
  });

  // Computed state

  bool get isLoading =>
      listStatus == InvoicesStatus.loading;

  bool get isLoadingDetails =>
      detailsStatus == InvoicesStatus.loading;

  bool get isBusy =>
      actionStatus == InvoiceActionStatus.loading;

  bool get isCreating =>
      isBusy && action == InvoiceAction.create;

  bool get isApproving =>
      isBusy && action == InvoiceAction.approve;

  bool get isCancelling =>
      isBusy && action == InvoiceAction.cancel;

  bool get hasFilters =>
      query.isNotEmpty ||
      statusFilter != null ||
      fromInclusive != null ||
      toExclusive != null;

  // Copy state

  InvoicesState copyWith({
    InvoicesStatus? listStatus,

    InvoicesStatus? detailsStatus,

    InvoiceActionStatus? actionStatus,

    List<InvoiceModel>? invoices,

    InvoiceModel? selectedInvoice,

    InvoiceModel? actionInvoice,

    InvoiceAction? action,

    int? actionTargetId,

    String? query,

    InvoiceStatus? statusFilter,

    DateTime? fromInclusive,

    DateTime? toExclusive,

    InvoiceFailure? listFailure,

    InvoiceFailure? detailsFailure,

    InvoiceFailure? actionFailure,

    bool? isRefreshing,

    bool clearSelectedInvoice = false,

    bool clearStatusFilter = false,

    bool clearFromDate = false,

    bool clearToDate = false,

    bool clearListFailure = false,

    bool clearDetailsFailure = false,

    bool clearActionFailure = false,

    bool clearActionInvoice = false,

    bool clearAction = false,
  }) {
    return InvoicesState(
      listStatus:
          listStatus ?? this.listStatus,

      detailsStatus:
          detailsStatus ?? this.detailsStatus,

      actionStatus: clearAction
          ? InvoiceActionStatus.idle
          : actionStatus ?? this.actionStatus,

      invoices: List.unmodifiable(
        invoices ?? this.invoices,
      ),

      selectedInvoice: clearSelectedInvoice
          ? null
          : selectedInvoice ?? this.selectedInvoice,

      actionInvoice: clearAction || clearActionInvoice
          ? null
          : actionInvoice ?? this.actionInvoice,

      action: clearAction
          ? null
          : action ?? this.action,

      actionTargetId: clearAction
          ? null
          : actionTargetId ?? this.actionTargetId,

      query: query ?? this.query,

      statusFilter: clearStatusFilter
          ? null
          : statusFilter ?? this.statusFilter,

      fromInclusive: clearFromDate
          ? null
          : fromInclusive ?? this.fromInclusive,

      toExclusive: clearToDate
          ? null
          : toExclusive ?? this.toExclusive,

      listFailure: clearListFailure
          ? null
          : listFailure ?? this.listFailure,

      detailsFailure: clearDetailsFailure
          ? null
          : detailsFailure ?? this.detailsFailure,

      actionFailure: clearAction || clearActionFailure
          ? null
          : actionFailure ?? this.actionFailure,

      isRefreshing:
          isRefreshing ?? this.isRefreshing,
    );
  }

  @override
  List<Object?> get props => [
    listStatus,
    detailsStatus,
    actionStatus,
    invoices,
    selectedInvoice,
    actionInvoice,
    action,
    actionTargetId,
    query,
    statusFilter,
    fromInclusive,
    toExclusive,
    listFailure,
    detailsFailure,
    actionFailure,
    isRefreshing,
  ];
}