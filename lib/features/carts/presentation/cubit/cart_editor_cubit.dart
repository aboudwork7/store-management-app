import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/users/data/models/user_model.dart';

import '../../data/dao/cart_draft_dao.dart';
import '../../data/models/cart_draft_model.dart';
import '../../data/models/cart_item_model.dart';
import '../../data/models/cart_model.dart';
import '../../data/models/discount_model.dart';
import '../../data/repositories/carts_repository.dart';

import '../../domain/cart_calculator.dart';
import '../../domain/cart_totals.dart';
import '../../domain/cart_validator.dart';

import 'cart_editor_state.dart';

class CartEditorCubit extends Cubit<CartEditorState> {
  final CartsRepository _repository;

  CancelToken? _loadCancelToken;
  CancelToken? _stockCancelToken;

  int _loadRequestId = 0;

  CartEditorCubit(this._repository)
      : super(const CartEditorState());

  // Initialization

  Future<void> initializeNew() {
    return _openDraft(
      (_) async => _repository.createDraft(),
      checkStock: false,
    );
  }

  Future<void> loadDraft(int cartId) {
    return _openDraft(
      (_) => _repository.getDraftById(cartId),
    );
  }

  Future<void> initializeFromRemoteCart(CartModel cart) {
    return _openDraft(
      (token) => _repository.createDraftFromRemoteCart(
        cart,
        cancelToken: token,
      ),
      isDirty: true,
    );
  }

  Future<void> _openDraft(
    Future<CartDraftModel> Function(CancelToken) loader, {
    bool checkStock = true,
    bool isDirty = false,
  }) async {
    if (isClosed || state.isSaving) return;

    _loadCancelToken?.cancel();
    _cancelStockRequest();

    final requestId = ++_loadRequestId;
    final token = CancelToken();

    _loadCancelToken = token;

    emit(
      const CartEditorState(
        status: CartEditorStatus.loading,
      ),
    );

    try {
      final draft = await loader(token);

      if (isClosed ||
          requestId != _loadRequestId ||
          token.isCancelled) {
        return;
      }

      emit(
        _evaluate(
          CartEditorState(
            status: CartEditorStatus.ready,
            isDirty: isDirty,
          ),
          draft,
          const {},
        ),
      );

      if (checkStock &&
          !draft.isInvoiced &&
          draft.items.isNotEmpty) {
        await refreshStock();
      }
    } catch (error) {
      if (isClosed ||
          requestId != _loadRequestId ||
          token.isCancelled) {
        return;
      }

      emit(
        CartEditorState(
          status: CartEditorStatus.failure,
          errorType: _mapError(error),
        ),
      );
    }
  }

  // Customer

  void selectCustomer(UserModel customer) {
    if (!state.canEdit) return;

    final draft = state.draft!;

    _updateDraft(
      draft.copyWith(
        customerKey: customer.recordKey,
        customerName: customer.fullName,
      ),
    );
  }

  void clearCustomer() {
    if (!state.canEdit) return;

    _updateDraft(
      state.draft!.copyWith(
        customerKey: '',
        customerName: '',
      ),
    );
  }

  // Products

  void addProduct(
    ProductModel product, {
    int quantity = 1,
  }) {
    if (!state.canEdit) return;

    if (quantity <= 0) {
      _emitIssue(CartValidationIssue.invalidQuantity);
      return;
    }

    final draft = state.draft!;
    final items = List<CartItemModel>.from(draft.items);

    final index = items.indexWhere(
      (item) => item.productKey == product.recordKey,
    );

    final currentQuantity =
        index == -1 ? 0 : items[index].quantity;

    if (quantity > CartItemModel.maxMinorAmount) {
      _emitIssue(CartValidationIssue.amountTooLarge);
      return;
    }

    final newQuantity = currentQuantity + quantity;

    final stock = Map<String, int>.from(
      state.availableStock,
    );

    stock[product.recordKey] = product.stock;

    if (newQuantity > product.stock) {
      _cancelStockRequest();

      emit(
        _evaluate(
          state.copyWith(
            isCheckingStock: false,
            clearStockError: true,
          ),
          draft,
          stock,
        ).copyWith(
          actionIssue:
              CartValidationIssue.insufficientStock,
        ),
      );

      return;
    }

    try {
      if (index == -1) {
        items.add(
          CartItemModel.fromProduct(
            product,
            quantity: quantity,
          ),
        );
      } else {
        items[index] = items[index].copyWith(
          quantity: newQuantity,
        );
      }

      _updateDraft(
        draft.copyWith(items: items),
        availableStock: stock,
        itemsChanged: true,
      );
    } on ArgumentError {
      _emitIssue(CartValidationIssue.amountTooLarge);
    }
  }

  // Quantity

  void setQuantity(
    String productKey,
    int quantity,
  ) {
    if (!state.canEdit) return;

    if (quantity <= 0) {
      _emitIssue(CartValidationIssue.invalidQuantity);
      return;
    }

    if (quantity > CartItemModel.maxMinorAmount) {
      _emitIssue(CartValidationIssue.amountTooLarge);
      return;
    }

    final draft = state.draft!;
    final items = List<CartItemModel>.from(draft.items);

    final index = items.indexWhere(
      (item) => item.productKey == productKey,
    );

    if (index == -1) return;

    if (items[index].quantity == quantity) return;

    try {
      items[index] = items[index].copyWith(
        quantity: quantity,
      );

      _updateDraft(
        draft.copyWith(items: items),
        itemsChanged: true,
      );
    } on ArgumentError {
      _emitIssue(CartValidationIssue.amountTooLarge);
    }
  }

  void increaseQuantity(String productKey) {
    if (!state.canEdit) return;

    for (final item in state.draft!.items) {
      if (item.productKey == productKey) {
        setQuantity(
          productKey,
          item.quantity + 1,
        );

        return;
      }
    }
  }

  void decreaseQuantity(String productKey) {
    if (!state.canEdit) return;

    for (final item in state.draft!.items) {
      if (item.productKey == productKey) {
        if (item.quantity > 1) {
          setQuantity(
            productKey,
            item.quantity - 1,
          );
        }

        return;
      }
    }
  }

  void removeItem(String productKey) {
    if (!state.canEdit) return;

    final draft = state.draft!;

    final items = draft.items
        .where(
          (item) => item.productKey != productKey,
        )
        .toList();

    if (items.length == draft.items.length) return;

    final stock = Map<String, int>.from(
      state.availableStock,
    )..remove(productKey);

    _updateDraft(
      draft.copyWith(items: items),
      availableStock: stock,
      itemsChanged: true,
    );
  }

  void clearItems() {
    if (!state.canEdit) return;

    _updateDraft(
      state.draft!.copyWith(
        items: [],
        discount: const DiscountModel.none(),
      ),
      availableStock: const {},
      itemsChanged: true,
    );
  }

  // Discount

  void setDiscount(DiscountModel discount) {
    if (!state.canEdit) return;

    _updateDraft(
      state.draft!.copyWith(
        discount: discount,
      ),
    );
  }

  void setFixedDiscount(int amountMinor) {
    if (!state.canEdit) return;

    try {
      setDiscount(
        DiscountModel.fixed(amountMinor),
      );
    } on ArgumentError {
      _emitIssue(CartValidationIssue.invalidDiscount);
    }
  }

  void setPercentageDiscount(int basisPoints) {
    if (!state.canEdit) return;

    try {
      setDiscount(
        DiscountModel.percentage(basisPoints),
      );
    } on ArgumentError {
      _emitIssue(CartValidationIssue.invalidDiscount);
    }
  }

  void clearDiscount() {
    setDiscount(const DiscountModel.none());
  }

  // Stock

  Future<void> refreshStock() async {
    if (!state.canEdit || isClosed) return;

    _cancelStockRequest();

    final draft = state.draft!;

    if (draft.items.isEmpty) {
      emit(
        _evaluate(
          state.copyWith(
            isCheckingStock: false,
            clearStockError: true,
          ),
          draft,
          const {},
        ),
      );

      return;
    }

    final token = CancelToken();
    _stockCancelToken = token;

    emit(
      state.copyWith(
        isCheckingStock: true,
        clearStockError: true,
      ),
    );

    try {
      final stock =
          await _repository.loadAvailableStock(
        draft.items.map(
          (item) => item.productKey,
        ),
        cancelToken: token,
      );

      if (isClosed ||
          token.isCancelled ||
          _stockCancelToken != token) {
        return;
      }

      emit(
        _evaluate(
          state.copyWith(
            isCheckingStock: false,
            clearStockError: true,
          ),
          state.draft!,
          stock,
        ),
      );
    } catch (error) {
      if (isClosed ||
          token.isCancelled ||
          _stockCancelToken != token) {
        return;
      }

      emit(
        state.copyWith(
          isCheckingStock: false,
          stockErrorType: _mapError(error),
        ),
      );
    } finally {
      if (_stockCancelToken == token) {
        _stockCancelToken = null;
      }
    }
  }

  // Save

  Future<bool> saveDraft() async {
    if (isClosed ||
        !state.canEdit ||
        state.isCheckingStock) {
      return false;
    }

    final draft = state.draft!;

    final issues = CartValidator.validateForSave(
      draft,
      availableStock: state.availableStock,
    );

    if (issues.isNotEmpty) {
      emit(
        state.copyWith(
          validationIssues: issues,
          saveStatus: CartSaveStatus.failure,
          saveErrorType: ApiErrorType.validation,
        ),
      );

      return false;
    }

    emit(
      state.copyWith(
        saveStatus: CartSaveStatus.saving,
        clearSaveError: true,
        clearActionIssue: true,
      ),
    );

    try {
      final savedDraft = await _repository.saveDraft(
        draft,
        availableStock: state.availableStock,
      );

      if (isClosed) return false;

      emit(
        _evaluate(
          state.copyWith(
            saveStatus: CartSaveStatus.success,
            isDirty: false,
            clearSaveError: true,
          ),
          savedDraft,
          state.availableStock,
        ),
      );

      return true;
    } on CartDraftValidationException catch (error) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          saveStatus: CartSaveStatus.failure,
          validationIssues: error.issues,
          saveErrorType: ApiErrorType.validation,
        ),
      );

      return false;
    } catch (error) {
      if (isClosed) return false;

      emit(
        state.copyWith(
          saveStatus: CartSaveStatus.failure,
          saveErrorType: _mapError(error),
        ),
      );

      return false;
    }
  }

  // State updates

  void _updateDraft(
    CartDraftModel draft, {
    Map<String, int>? availableStock,
    bool itemsChanged = false,
  }) {
    if (!state.canEdit) return;

    if (itemsChanged) {
      _cancelStockRequest();
    }

    final updatedDraft = draft.copyWith(
      updatedAt: DateTime.now().toUtc(),
    );

    emit(
      _evaluate(
        state.copyWith(
          isDirty: true,
          saveStatus: CartSaveStatus.idle,
          isCheckingStock:
              itemsChanged ? false : state.isCheckingStock,
          clearSaveError: true,
          clearActionIssue: true,
          clearStockError: itemsChanged,
        ),
        updatedDraft,
        availableStock ?? state.availableStock,
      ),
    );
  }

  CartEditorState _evaluate(
    CartEditorState base,
    CartDraftModel draft,
    Map<String, int> stock,
  ) {
    final issues = CartValidator.validateForSave(
      draft,
      availableStock: stock,
    );

    CartTotals? totals;

    try {
      totals = CartCalculator.calculateDraft(draft);
    } on CartCalculationException {
      totals = null;
    }

    return base.copyWith(
      draft: draft,
      totals: totals,
      clearTotals: totals == null,
      availableStock: stock,
      validationIssues: issues,
    );
  }

  void _emitIssue(CartValidationIssue issue) {
    if (isClosed) return;

    emit(
      state.copyWith(
        actionIssue: issue,
      ),
    );
  }

  void clearActionIssue() {
    if (isClosed) return;

    emit(
      state.copyWith(
        clearActionIssue: true,
      ),
    );
  }

  void _cancelStockRequest() {
    _stockCancelToken?.cancel();
    _stockCancelToken = null;
  }

  ApiErrorType _mapError(Object error) {
    if (error is ApiException) {
      return error.type;
    }

    if (error is DioException) {
      return ApiException.fromDioException(error).type;
    }

    if (error is CartDraftValidationException ||
        error is CartCalculationException ||
        error is ArgumentError) {
      return ApiErrorType.validation;
    }

    return ApiErrorType.unknown;
  }

  @override
  Future<void> close() {
    _loadRequestId++;
    _loadCancelToken?.cancel();
    _cancelStockRequest();

    return super.close();
  }
}