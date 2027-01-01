import 'package:equatable/equatable.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../products/data/models/product_model.dart';

enum FavoritesStatus {
  initial,
  loading,
  success,
  failure,
}

class FavoritesState extends Equatable {
  final FavoritesStatus keysStatus;
  final FavoritesStatus productsStatus;

  final Set<String> favoriteKeys;
  final List<ProductModel> products;
  final Set<String> pendingKeys;
  final Set<String> missingKeys;
  final Set<String> failedKeys;

  final ApiErrorType? keysErrorType;
  final ApiErrorType? productsErrorType;
  final ApiErrorType? mutationErrorType;

  final String? mutationErrorKey;

  FavoritesState({
    this.keysStatus = FavoritesStatus.initial,
    this.productsStatus = FavoritesStatus.initial,
    Set<String> favoriteKeys = const {},
    List<ProductModel> products = const [],
    Set<String> pendingKeys = const {},
    Set<String> missingKeys = const {},
    Set<String> failedKeys = const {},
    this.keysErrorType,
    this.productsErrorType,
    this.mutationErrorType,
    this.mutationErrorKey,
  })  : favoriteKeys = Set.unmodifiable(favoriteKeys),
        products = List.unmodifiable(products),
        pendingKeys = Set.unmodifiable(pendingKeys),
        missingKeys = Set.unmodifiable(missingKeys),
        failedKeys = Set.unmodifiable(failedKeys);

  int get total => favoriteKeys.length;

  bool isFavorite(String productKey) {
    return favoriteKeys.contains(productKey);
  }

  bool isPending(String productKey) {
    return pendingKeys.contains(productKey);
  }

  bool get hasPartialError => failedKeys.isNotEmpty;

  FavoritesState copyWith({
    FavoritesStatus? keysStatus,
    FavoritesStatus? productsStatus,
    Set<String>? favoriteKeys,
    List<ProductModel>? products,
    Set<String>? pendingKeys,
    Set<String>? missingKeys,
    Set<String>? failedKeys,
    ApiErrorType? keysErrorType,
    ApiErrorType? productsErrorType,
    ApiErrorType? mutationErrorType,
    String? mutationErrorKey,
    bool clearKeysError = false,
    bool clearProductsError = false,
    bool clearMutationError = false,
  }) {
    return FavoritesState(
      keysStatus: keysStatus ?? this.keysStatus,
      productsStatus: productsStatus ?? this.productsStatus,
      favoriteKeys: favoriteKeys ?? this.favoriteKeys,
      products: products ?? this.products,
      pendingKeys: pendingKeys ?? this.pendingKeys,
      missingKeys: missingKeys ?? this.missingKeys,
      failedKeys: failedKeys ?? this.failedKeys,
      keysErrorType: clearKeysError
          ? null
          : keysErrorType ?? this.keysErrorType,
      productsErrorType: clearProductsError
          ? null
          : productsErrorType ?? this.productsErrorType,
      mutationErrorType: clearMutationError
          ? null
          : mutationErrorType ?? this.mutationErrorType,
      mutationErrorKey: clearMutationError
          ? null
          : mutationErrorKey ?? this.mutationErrorKey,
    );
  }

  @override
  List<Object?> get props => [
        keysStatus,
        productsStatus,
        favoriteKeys,
        products,
        pendingKeys,
        missingKeys,
        failedKeys,
        keysErrorType,
        productsErrorType,
        mutationErrorType,
        mutationErrorKey,
      ];
}