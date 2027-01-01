import 'package:equatable/equatable.dart';

import 'package:store/core/errors/exceptions.dart';

import '../../data/models/cart_draft_model.dart';
import '../../domain/cart_totals.dart';
import '../../domain/cart_validator.dart';

enum CartEditorStatus {
  initial,
  loading,
  ready,
  failure,
}

enum CartSaveStatus {
  idle,
  saving,
  success,
  failure,
}

class CartEditorState extends Equatable {
  final CartEditorStatus status;
  final CartSaveStatus saveStatus;

  final CartDraftModel? draft;
  final CartTotals? totals;

  final Map<String, int> availableStock;
  final List<CartValidationIssue> validationIssues;

  final CartValidationIssue? actionIssue;

  final ApiErrorType? errorType;
  final ApiErrorType? saveErrorType;
  final ApiErrorType? stockErrorType;

  final bool isCheckingStock;
  final bool isDirty;

  const CartEditorState({
    this.status = CartEditorStatus.initial,
    this.saveStatus = CartSaveStatus.idle,
    this.draft,
    this.totals,
    this.availableStock = const {},
    this.validationIssues = const [],
    this.actionIssue,
    this.errorType,
    this.saveErrorType,
    this.stockErrorType,
    this.isCheckingStock = false,
    this.isDirty = false,
  });

  bool get isLoading =>
      status == CartEditorStatus.loading;

  bool get isSaving =>
      saveStatus == CartSaveStatus.saving;

  bool get isSaved =>
      saveStatus == CartSaveStatus.success;

  bool get canEdit =>
      status == CartEditorStatus.ready &&
      draft != null &&
      !draft!.isInvoiced &&
      !isSaving;

  bool get canSave =>
      canEdit &&
      !isCheckingStock &&
      validationIssues.isEmpty &&
      totals != null;

  CartEditorState copyWith({
    CartEditorStatus? status,
    CartSaveStatus? saveStatus,
    CartDraftModel? draft,
    CartTotals? totals,
    Map<String, int>? availableStock,
    List<CartValidationIssue>? validationIssues,
    CartValidationIssue? actionIssue,
    ApiErrorType? errorType,
    ApiErrorType? saveErrorType,
    ApiErrorType? stockErrorType,
    bool? isCheckingStock,
    bool? isDirty,
    bool clearTotals = false,
    bool clearActionIssue = false,
    bool clearError = false,
    bool clearSaveError = false,
    bool clearStockError = false,
  }) {
    return CartEditorState(
      status: status ?? this.status,
      saveStatus: saveStatus ?? this.saveStatus,
      draft: draft ?? this.draft,

      totals: clearTotals
          ? null
          : totals ?? this.totals,

      availableStock: Map.unmodifiable(
        availableStock ?? this.availableStock,
      ),

      validationIssues: List.unmodifiable(
        validationIssues ?? this.validationIssues,
      ),

      actionIssue: clearActionIssue
          ? null
          : actionIssue ?? this.actionIssue,

      errorType: clearError
          ? null
          : errorType ?? this.errorType,

      saveErrorType: clearSaveError
          ? null
          : saveErrorType ?? this.saveErrorType,

      stockErrorType: clearStockError
          ? null
          : stockErrorType ?? this.stockErrorType,

      isCheckingStock:
          isCheckingStock ?? this.isCheckingStock,

      isDirty: isDirty ?? this.isDirty,
    );
  }

  @override
  List<Object?> get props => [
    status,
    saveStatus,
    draft,
    totals,
    availableStock,
    validationIssues,
    actionIssue,
    errorType,
    saveErrorType,
    stockErrorType,
    isCheckingStock,
    isDirty,
  ];
}