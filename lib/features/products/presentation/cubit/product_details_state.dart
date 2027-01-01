import 'package:equatable/equatable.dart';

import '../../../../core/errors/exceptions.dart';
import '../../data/models/category_model.dart';
import '../../data/models/product_model.dart';

enum ProductDetailsStatus {
  initial,
  loading,
  success,
  failure,
  deleted,
}

enum ProductAction {
  none,
  add,
  update,
  delete,
}

enum ProductActionStatus {
  idle,
  running,
  success,
  failure,
}

class ProductDetailsState extends Equatable {
  final ProductDetailsStatus status;
  final ProductDetailsStatus categoriesStatus;

  final ProductModel? product;
  final List<CategoryModel> categories;

  final ProductAction action;
  final ProductActionStatus actionStatus;

  final ApiErrorType? errorType;
  final ApiErrorType? actionErrorType;
  final ApiErrorType? categoriesErrorType;

  ProductDetailsState({
    this.status = ProductDetailsStatus.initial,
    this.categoriesStatus = ProductDetailsStatus.initial,
    this.product,
    List<CategoryModel> categories = const [],
    this.action = ProductAction.none,
    this.actionStatus = ProductActionStatus.idle,
    this.errorType,
    this.actionErrorType,
    this.categoriesErrorType,
  }) : categories = List.unmodifiable(categories);

  bool get isBusy =>
      actionStatus == ProductActionStatus.running;

  bool get isSaving =>
      isBusy &&
      (action == ProductAction.add ||
          action == ProductAction.update);

  bool get isDeleting =>
      isBusy && action == ProductAction.delete;

  ProductDetailsState copyWith({
    ProductDetailsStatus? status,
    ProductDetailsStatus? categoriesStatus,
    ProductModel? product,
    List<CategoryModel>? categories,
    ProductAction? action,
    ProductActionStatus? actionStatus,
    ApiErrorType? errorType,
    ApiErrorType? actionErrorType,
    ApiErrorType? categoriesErrorType,
    bool clearProduct = false,
    bool clearError = false,
    bool clearActionError = false,
    bool clearCategoriesError = false,
  }) {
    return ProductDetailsState(
      status: status ?? this.status,
      categoriesStatus:
          categoriesStatus ?? this.categoriesStatus,
      product: clearProduct
          ? null
          : product ?? this.product,
      categories: categories ?? this.categories,
      action: action ?? this.action,
      actionStatus: actionStatus ?? this.actionStatus,
      errorType:
          clearError ? null : errorType ?? this.errorType,
      actionErrorType: clearActionError
          ? null
          : actionErrorType ?? this.actionErrorType,
      categoriesErrorType: clearCategoriesError
          ? null
          : categoriesErrorType ??
              this.categoriesErrorType,
    );
  }

  @override
  List<Object?> get props => [
        status,
        categoriesStatus,
        product,
        categories,
        action,
        actionStatus,
        errorType,
        actionErrorType,
        categoriesErrorType,
      ];
}