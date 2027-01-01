import 'dart:math';

import 'package:dio/dio.dart';

import '../../../../core/errors/exceptions.dart';

import '../../../products/data/datasources/products_remote_datasource.dart';
import '../../../products/data/models/product_model.dart';
import '../../../products/data/repositories/products_repository.dart';

import '../../../users/data/datasources/users_remote_datasource.dart';
import '../../../users/data/models/user_model.dart';
import '../../../users/data/repositories/users_repository.dart';

import '../../domain/cart_calculator.dart';
import '../../domain/cart_totals.dart';
import '../../domain/cart_validator.dart';

import '../dao/cart_draft_dao.dart';
import '../datasources/carts_remote_datasource.dart';
import '../models/cart_draft_model.dart';
import '../models/cart_model.dart';
import '../models/discount_model.dart';

class CartsRepository {
  final CartsRemoteDataSource _remoteDataSource;
  final CartDraftDao _draftDao;
  final ProductsRepository _productsRepository;
  final UsersRepository _usersRepository;

  final int accountId;

  CartsRepository(
    this._remoteDataSource,
    this._draftDao,
    this._productsRepository,
    this._usersRepository, {
    required this.accountId,
  }) {
    if (accountId <= 0 ||
        _productsRepository.accountId != accountId ||
        _usersRepository.accountId != accountId) {
      throw ArgumentError(
        'Invalid repository account',
      );
    }
  }

  // Get remote carts with pagination.
  Future<CartsPage> fetchRemoteCarts({
    int limit = 20,
    int skip = 0,
    int? userId,
    CancelToken? cancelToken,
  }) async {
    if (limit < 0 || skip < 0) {
      throw ArgumentError(
        'Invalid pagination values',
      );
    }

    if (userId == null) {
      return _remoteDataSource.fetchCarts(
        limit: limit,
        skip: skip,
        cancelToken: cancelToken,
      );
    }

    final page =
        await _remoteDataSource.fetchCartsByUser(
      userId,
      cancelToken: cancelToken,
    );

    _checkCancelled(cancelToken);

    final carts = page.carts;

    final start = min(skip, carts.length);

    final end = limit == 0
        ? carts.length
        : min(start + limit, carts.length);

    return CartsPage(
      carts: carts.sublist(start, end),
      total: carts.length,
      skip: skip,
      limit: limit,
    );
  }

  // Get remote cart details.
  Future<CartModel> fetchRemoteCartById(
    int cartId, {
    CancelToken? cancelToken,
  }) {
    return _remoteDataSource.fetchCartById(
      cartId,
      cancelToken: cancelToken,
    );
  }

  // Get all locally saved cart drafts.
  Future<List<CartDraftModel>> getDrafts({
    CartDraftStatus? status,
  }) {
    return _draftDao.getAll(
      accountId: accountId,
      status: status,
    );
  }

  // Get a single saved draft.
  Future<CartDraftModel> getDraftById(
    int cartId,
  ) async {
    final draft = await _draftDao.getById(
      accountId: accountId,
      cartId: cartId,
    );

    if (draft == null) {
      throw const ApiException(
        type: ApiErrorType.notFound,
      );
    }

    return draft;
  }

  // Create a new empty draft in memory.
  CartDraftModel createDraft() {
    return CartDraftModel.empty(
      accountId: accountId,
    );
  }

  // Create a local draft from a remote cart.
  Future<CartDraftModel> createDraftFromRemoteCart(
    CartModel cart, {
    CancelToken? cancelToken,
  }) async {
    final customer =
        await _usersRepository.getUserByKey(
      cart.customerKey,
      cancelToken: cancelToken,
    );

    _checkCancelled(cancelToken);

    final items = cart.items
        .map((item) => item.toDraftItem())
        .toList();

    final subtotal =
        CartCalculator.calculateSubtotal(items);

    final originalDiscount =
        subtotal - cart.discountedTotalMinor;

    final discount = originalDiscount > 0
        ? DiscountModel.fixed(originalDiscount)
        : const DiscountModel.none();

    return createDraft().copyWith(
      customerKey: customer.recordKey,
      customerName: customer.fullName,
      currencyCode: cart.currencyCode,
      discount: discount,
      items: items,
    );
  }

  // Save a local draft.
  Future<CartDraftModel> saveDraft(
    CartDraftModel draft, {
    Map<String, int>? availableStock,
  }) async {
    _checkAccount(draft);

    final issues = CartValidator.validateForSave(
      draft,
      availableStock: availableStock,
    );

    if (issues.isNotEmpty) {
      throw CartDraftValidationException(issues);
    }

    return _draftDao.saveDraft(
      accountId: accountId,
      draft: draft,
    );
  }

  // Delete a local draft.
  Future<void> deleteDraft(int cartId) {
    return _draftDao.deleteDraft(
      accountId: accountId,
      cartId: cartId,
    );
  }

  // Search and load customers.
  Future<UsersPage> fetchCustomers({
    int limit = 20,
    int skip = 0,
    String query = '',
    CancelToken? cancelToken,
  }) {
    return _usersRepository.fetchUsers(
      limit: limit,
      skip: skip,
      query: query,
      sort: UserSort.nameAsc,
      cancelToken: cancelToken,
    );
  }

  // Get customer details.
  Future<UserModel> getCustomerByKey(
    String customerKey, {
    CancelToken? cancelToken,
  }) {
    return _usersRepository.getUserByKey(
      customerKey,
      cancelToken: cancelToken,
    );
  }

  // Search and load products.
  Future<ProductsPage> fetchProducts({
    int limit = 20,
    int skip = 0,
    String query = '',
    String? category,
    CancelToken? cancelToken,
  }) {
    return _productsRepository.fetchProducts(
      limit: limit,
      skip: skip,
      query: query,
      category: category,
      sort: ProductSort.titleAsc,
      cancelToken: cancelToken,
    );
  }

  // Get product details.
  Future<ProductModel> getProductByKey(
    String productKey, {
    CancelToken? cancelToken,
  }) {
    return _productsRepository.getProductByKey(
      productKey,
      cancelToken: cancelToken,
    );
  }

  // Load current stock for selected products.
  Future<Map<String, int>> loadAvailableStock(
    Iterable<String> productKeys, {
    CancelToken? cancelToken,
  }) async {
    final keys = productKeys.toSet().toList();

    final stocks = <String, int>{};

    const batchSize = 4;

    for (int i = 0; i < keys.length; i += batchSize) {
      _checkCancelled(cancelToken);

      final batch = keys.sublist(
        i,
        min(i + batchSize, keys.length),
      );

      final results = await Future.wait(
        batch.map((key) async {
          try {
            final product =
                await _productsRepository.getProductByKey(
              key,
              cancelToken: cancelToken,
            );

            return MapEntry(key, product.stock);
          } on ApiException catch (error) {
            if (error.type == ApiErrorType.notFound) {
              return MapEntry(key, 0);
            }

            rethrow;
          }
        }),
      );

      _checkCancelled(cancelToken);

      stocks.addEntries(results);
    }

    return stocks;
  }

  // Calculate draft totals.
  CartTotals calculateTotals(
    CartDraftModel draft,
  ) {
    _checkAccount(draft);

    return CartCalculator.calculateDraft(draft);
  }

  // Validate draft before invoice creation.
  List<CartValidationIssue> validateForInvoice(
    CartDraftModel draft, {
    Map<String, int>? availableStock,
  }) {
    _checkAccount(draft);

    return CartValidator.validateForInvoice(
      draft,
      availableStock: availableStock,
    );
  }

  // Verify draft account ownership.
  void _checkAccount(CartDraftModel draft) {
    if (draft.accountId != accountId) {
      throw const ApiException(
        type: ApiErrorType.forbidden,
      );
    }
  }

  void _checkCancelled(CancelToken? cancelToken) {
    if (cancelToken?.isCancelled ?? false) {
      throw const ApiException(
        type: ApiErrorType.cancelled,
      );
    }
  }
}