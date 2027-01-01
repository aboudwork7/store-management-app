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
import 'package:store/features/carts/data/models/discount_model.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';
import 'package:store/features/carts/domain/cart_validator.dart';
import 'package:store/features/products/data/datasources/products_remote_datasource.dart';
import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/products/data/repositories/products_repository.dart';
import 'package:store/features/users/data/datasources/users_remote_datasource.dart';
import 'package:store/features/users/data/models/user_model.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';

class MockCartsRemoteDataSource extends Mock
    implements CartsRemoteDataSource {}

class MockCartDraftDao extends Mock implements CartDraftDao {}

class MockProductsRepository extends Mock
    implements ProductsRepository {}

class MockUsersRepository extends Mock
    implements UsersRepository {}

class MockCartModel extends Mock implements CartModel {}

void main() {
  const accountId = 1;
  const customerKey = 'remote:5';
  const productKey = 'remote:10';
  const secondProductKey = 'remote:20';

  final now = DateTime.utc(2026, 1, 1);

  const customer = UserModel(
    recordKey: customerKey,
    remoteId: 5,
    firstName: 'Ahmed',
    lastName: 'Ali',
    email: 'ahmed@example.com',
  );

  final product = ProductModel(
    recordKey: productKey,
    remoteId: 10,
    title: 'Keyboard',
    category: 'electronics',
    price: 25.0,
    stock: 10,
  );

  final secondProduct = ProductModel(
    recordKey: secondProductKey,
    remoteId: 20,
    title: 'Mouse',
    category: 'electronics',
    price: 10.0,
    stock: 8,
  );

  final cartItem = CartItemModel.fromProduct(
    product,
    quantity: 2,
  );

  CartDraftModel makeDraft({
    int account = accountId,
    int? id,
    bool empty = false,
  }) {
    return CartDraftModel(
      id: id,
      accountId: account,
      customerKey: empty ? '' : customerKey,
      customerName: empty ? '' : customer.fullName,
      items: empty ? const [] : [cartItem],
      createdAt: now,
      updatedAt: now,
    );
  }

  Matcher apiError(ApiErrorType type) {
    return isA<ApiException>().having(
      (error) => error.type,
      'type',
      type,
    );
  }

  Matcher validationIssue(CartValidationIssue issue) {
    return isA<CartDraftValidationException>().having(
      (error) => error.issues,
      'issues',
      contains(issue),
    );
  }

  late MockCartsRemoteDataSource remote;
  late MockCartDraftDao dao;
  late MockProductsRepository products;
  late MockUsersRepository users;
  late CartsRepository repository;

  setUpAll(() {
    registerFallbackValue(makeDraft());
  });

  setUp(() {
    remote = MockCartsRemoteDataSource();
    dao = MockCartDraftDao();
    products = MockProductsRepository();
    users = MockUsersRepository();

    when(() => products.accountId).thenReturn(accountId);
    when(() => users.accountId).thenReturn(accountId);

    repository = CartsRepository(
      remote,
      dao,
      products,
      users,
      accountId: accountId,
    );
  });

  MockCartModel makeRemoteCart({
    int discountedTotalMinor = 4500,
  }) {
    final cart = MockCartModel();

    final remoteItem = CartItemModel(
      productKey: productKey,
      productName: product.title,
      unitPriceMinor: 2500,
      quantity: 2,
      remoteTotalMinor: 5000,
      remoteDiscountedTotalMinor: 4500,
    );

    when(() => cart.customerKey).thenReturn(customerKey);
    when(() => cart.currencyCode).thenReturn('USD');
    when(() => cart.items).thenReturn([remoteItem]);
    when(() => cart.discountedTotalMinor)
        .thenReturn(discountedTotalMinor);

    return cart;
  }

  group('CartsRepository - Account configuration', () {
    test('accepts matching positive account IDs', () {
      expect(repository.accountId, accountId);
    });

    test('rejects invalid account ID', () {
      expect(
        () => CartsRepository(
          remote, dao, products, users, accountId: 0,
        ),
        throwsArgumentError,
      );
    });

    test('rejects mismatched products account', () {
      when(() => products.accountId).thenReturn(2);

      expect(
        () => CartsRepository(
          remote, dao, products, users, accountId: accountId,
        ),
        throwsArgumentError,
      );
    });

    test('rejects mismatched users account', () {
      when(() => users.accountId).thenReturn(2);

      expect(
        () => CartsRepository(
          remote, dao, products, users, accountId: accountId,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CartsRepository - Remote carts', () {
    test('delegates ordinary remote pagination', () async {
      final token = CancelToken();
      final page = CartsPage(
        carts: [MockCartModel()],
        total: 25,
        skip: 10,
        limit: 5,
      );

      when(
        () => remote.fetchCarts(
          limit: 5,
          skip: 10,
          cancelToken: token,
        ),
      ).thenAnswer((_) async => page);

      final result = await repository.fetchRemoteCarts(
        limit: 5,
        skip: 10,
        cancelToken: token,
      );

      expect(result, same(page));

      verify(
        () => remote.fetchCarts(
          limit: 5,
          skip: 10,
          cancelToken: token,
        ),
      ).called(1);
    });

    test('applies local pagination to carts filtered by customer', () async {
      final token = CancelToken();
      final carts = List<CartModel>.generate(
        5,
        (_) => MockCartModel(),
      );

      when(
        () => remote.fetchCartsByUser(
          5,
          cancelToken: token,
        ),
      ).thenAnswer((_) async => CartsPage(
        carts: carts,
        total: carts.length,
        skip: 0,
        limit: 0,
      ));

      final result = await repository.fetchRemoteCarts(
        userId: 5,
        skip: 1,
        limit: 2,
        cancelToken: token,
      );

      expect(result.carts, carts.sublist(1, 3));
      expect(result.total, 5);
      expect(result.skip, 1);
      expect(result.limit, 2);
    });

    test('limit zero returns all remaining customer carts', () async {
      final carts = List<CartModel>.generate(
        4,
        (_) => MockCartModel(),
      );

      when(
        () => remote.fetchCartsByUser(5, cancelToken: null),
      ).thenAnswer((_) async => CartsPage(
        carts: carts,
        total: 4,
        skip: 0,
        limit: 0,
      ));

      final result = await repository.fetchRemoteCarts(
        userId: 5,
        skip: 1,
        limit: 0,
      );

      expect(result.carts, carts.sublist(1));
      expect(result.total, 4);
    });

    test('skip beyond customer cart count returns empty page', () async {
      when(
        () => remote.fetchCartsByUser(5, cancelToken: null),
      ).thenAnswer((_) async => CartsPage(
        carts: [MockCartModel()],
        total: 1,
        skip: 0,
        limit: 0,
      ));

      final result = await repository.fetchRemoteCarts(
        userId: 5,
        skip: 10,
        limit: 5,
      );

      expect(result.carts, isEmpty);
      expect(result.total, 1);
      expect(result.skip, 10);
    });

    test('rejects negative limit and skip', () async {
      await expectLater(
        repository.fetchRemoteCarts(limit: -1),
        throwsArgumentError,
      );

      await expectLater(
        repository.fetchRemoteCarts(skip: -1),
        throwsArgumentError,
      );

      verifyZeroInteractions(remote);
    });

    test('checks cancellation after customer carts return', () async {
      final token = CancelToken();

      when(
        () => remote.fetchCartsByUser(5, cancelToken: token),
      ).thenAnswer((_) async {
        token.cancel();

        return CartsPage(
          carts: [],
          total: 0,
          skip: 0,
          limit: 0,
        );
      });

      await expectLater(
        repository.fetchRemoteCarts(userId: 5, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );
    });

    test('delegates remote cart details request', () async {
      final cart = MockCartModel();
      final token = CancelToken();

      when(
        () => remote.fetchCartById(7, cancelToken: token),
      ).thenAnswer((_) async => cart);

      expect(
        await repository.fetchRemoteCartById(7, cancelToken: token),
        same(cart),
      );
    });

    test('propagates remote cart error', () async {
      when(
        () => remote.fetchCartById(7, cancelToken: null),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.notFound);
      });

      await expectLater(
        repository.fetchRemoteCartById(7),
        throwsA(apiError(ApiErrorType.notFound)),
      );
    });
  });

  group('CartsRepository - Local drafts', () {
    test('gets all drafts for current account', () async {
      final drafts = [makeDraft(id: 7)];

      when(
        () => dao.getAll(accountId: accountId, status: null),
      ).thenAnswer((_) async => drafts);

      expect(await repository.getDrafts(), same(drafts));

      verify(
        () => dao.getAll(accountId: accountId, status: null),
      ).called(1);
    });

    test('forwards draft status filter', () async {
      final drafts = [
        makeDraft(id: 7).copyWith(status: CartDraftStatus.invoiced),
      ];

      when(
        () => dao.getAll(
          accountId: accountId,
          status: CartDraftStatus.invoiced,
        ),
      ).thenAnswer((_) async => drafts);

      expect(
        await repository.getDrafts(status: CartDraftStatus.invoiced),
        same(drafts),
      );
    });

    test('loads saved draft by ID for current account', () async {
      final saved = makeDraft(id: 7);

      when(
        () => dao.getById(accountId: accountId, cartId: 7),
      ).thenAnswer((_) async => saved);

      expect(await repository.getDraftById(7), same(saved));
    });

    test('reports not found for missing local draft', () async {
      when(
        () => dao.getById(accountId: accountId, cartId: 99),
      ).thenAnswer((_) async => null);

      await expectLater(
        repository.getDraftById(99),
        throwsA(apiError(ApiErrorType.notFound)),
      );
    });

    test('creates empty in-memory draft with current account', () {
      final draft = repository.createDraft();

      expect(draft.accountId, accountId);
      expect(draft.isNew, isTrue);
      expect(draft.isEmpty, isTrue);
      expect(draft.hasCustomer, isFalse);
      expect(draft.currencyCode, 'USD');
      expect(draft.discount, const DiscountModel.none());
      expect(draft.status, CartDraftStatus.draft);
      expect(draft.createdAt.isUtc, isTrue);
      expect(draft.updatedAt, draft.createdAt);

      verifyZeroInteractions(dao);
    });

    test('deletes draft only for current account', () async {
      when(
        () => dao.deleteDraft(accountId: accountId, cartId: 7),
      ).thenAnswer((_) async {});

      await repository.deleteDraft(7);

      verify(
        () => dao.deleteDraft(accountId: accountId, cartId: 7),
      ).called(1);
    });
  });

  group('CartsRepository - Import remote cart', () {
    test('imports customer, items and original fixed discount', () async {
      final remoteCart = makeRemoteCart();
      final token = CancelToken();

      when(
        () => users.getUserByKey(customerKey, cancelToken: token),
      ).thenAnswer((_) async => customer);

      final result = await repository.createDraftFromRemoteCart(
        remoteCart,
        cancelToken: token,
      );

      expect(result.accountId, accountId);
      expect(result.id, isNull);
      expect(result.status, CartDraftStatus.draft);
      expect(result.customerKey, customerKey);
      expect(result.customerName, customer.fullName);
      expect(result.currencyCode, 'USD');
      expect(result.items, hasLength(1));
      expect(result.items.single.productKey, productKey);
      expect(result.items.single.quantity, 2);
      expect(result.items.single.lineTotalMinor, 5000);
      expect(result.items.single.remoteTotalMinor, isNull);
      expect(result.items.single.remoteDiscountedTotalMinor, isNull);
      expect(result.discount, DiscountModel.fixed(500));

      final totals = repository.calculateTotals(result);
      expect(totals.subtotalMinor, 5000);
      expect(totals.totalMinor, 4500);

      verifyZeroInteractions(dao);
    });

    test('imports without discount when remote total equals subtotal',
        () async {
      final remoteCart = makeRemoteCart(discountedTotalMinor: 5000);

      when(
        () => users.getUserByKey(customerKey, cancelToken: null),
      ).thenAnswer((_) async => customer);

      final result = await repository.createDraftFromRemoteCart(remoteCart);

      expect(result.discount, const DiscountModel.none());
      expect(repository.calculateTotals(result).totalMinor, 5000);
    });

    test('does not create negative discount when remote total is higher',
        () async {
      final remoteCart = makeRemoteCart(discountedTotalMinor: 6000);

      when(
        () => users.getUserByKey(customerKey, cancelToken: null),
      ).thenAnswer((_) async => customer);

      final result = await repository.createDraftFromRemoteCart(remoteCart);

      expect(result.discount, const DiscountModel.none());
      expect(repository.calculateTotals(result).totalMinor, 5000);
    });

    test('propagates missing customer error during import', () async {
      final remoteCart = makeRemoteCart();

      when(
        () => users.getUserByKey(customerKey, cancelToken: null),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.notFound);
      });

      await expectLater(
        repository.createDraftFromRemoteCart(remoteCart),
        throwsA(apiError(ApiErrorType.notFound)),
      );

      verifyZeroInteractions(dao);
    });

    test('checks cancellation after loading customer', () async {
      final remoteCart = makeRemoteCart();
      final token = CancelToken();

      when(
        () => users.getUserByKey(customerKey, cancelToken: token),
      ).thenAnswer((_) async {
        token.cancel();
        return customer;
      });

      await expectLater(
        repository.createDraftFromRemoteCart(remoteCart, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyZeroInteractions(dao);
    });
  });

  group('CartsRepository - Save validation', () {
    test('saves valid draft in current account', () async {
      final draft = makeDraft();
      final saved = draft.copyWith(id: 7);

      when(
        () => dao.saveDraft(accountId: accountId, draft: draft),
      ).thenAnswer((_) async => saved);

      final result = await repository.saveDraft(
        draft,
        availableStock: {productKey: 10},
      );

      expect(result, same(saved));

      verify(
        () => dao.saveDraft(accountId: accountId, draft: draft),
      ).called(1);
    });

    test('rejects saving draft from another account', () async {
      await expectLater(
        repository.saveDraft(makeDraft(account: 2)),
        throwsA(apiError(ApiErrorType.forbidden)),
      );

      verifyZeroInteractions(dao);
    });

    test('rejects saving empty draft before DAO', () async {
      await expectLater(
        repository.saveDraft(makeDraft(empty: true)),
        throwsA(
          isA<CartDraftValidationException>().having(
            (error) => error.issues,
            'issues',
            containsAll([
              CartValidationIssue.customerRequired,
              CartValidationIssue.itemsRequired,
            ]),
          ),
        ),
      );

      verifyZeroInteractions(dao);
    });

    test('rejects saving draft when stock is insufficient', () async {
      await expectLater(
        repository.saveDraft(
          makeDraft(),
          availableStock: {productKey: 1},
        ),
        throwsA(validationIssue(CartValidationIssue.insufficientStock)),
      );

      verifyZeroInteractions(dao);
    });

    test('rejects saving already invoiced cart', () async {
      final draft = makeDraft(id: 7).copyWith(
        status: CartDraftStatus.invoiced,
      );

      await expectLater(
        repository.saveDraft(draft),
        throwsA(validationIssue(CartValidationIssue.alreadyInvoiced)),
      );

      verifyZeroInteractions(dao);
    });

    test('propagates DAO save failure without replacing error', () async {
      final draft = makeDraft();
      final failure = StateError('Database unavailable');

      when(
        () => dao.saveDraft(accountId: accountId, draft: draft),
      ).thenAnswer((_) async => throw failure);

      await expectLater(
        repository.saveDraft(draft),
        throwsA(same(failure)),
      );
    });
  });

  group('CartsRepository - Customer and product lookup', () {
    test('searches customers sorted by name ascending', () async {
      final token = CancelToken();
      final page = UsersPage(
        users: [customer],
        total: 1,
        skip: 0,
        limit: 10,
      );

      when(
        () => users.fetchUsers(
          limit: 10,
          skip: 0,
          query: 'Ahmed',
          sort: UserSort.nameAsc,
          cancelToken: token,
        ),
      ).thenAnswer((_) async => page);

      final result = await repository.fetchCustomers(
        limit: 10,
        skip: 0,
        query: 'Ahmed',
        cancelToken: token,
      );

      expect(result, same(page));

      verify(
        () => users.fetchUsers(
          limit: 10,
          skip: 0,
          query: 'Ahmed',
          sort: UserSort.nameAsc,
          cancelToken: token,
        ),
      ).called(1);
    });

    test('gets customer by record key', () async {
      final token = CancelToken();

      when(
        () => users.getUserByKey(customerKey, cancelToken: token),
      ).thenAnswer((_) async => customer);

      final result = await repository.getCustomerByKey(
        customerKey,
        cancelToken: token,
      );

      expect(result, same(customer));
    });

    test('searches products sorted by title ascending', () async {
      final token = CancelToken();
      final page = ProductsPage(
        products: [product],
        total: 1,
        skip: 0,
        limit: 10,
      );

      when(
        () => products.fetchProducts(
          limit: 10,
          skip: 0,
          query: 'Keyboard',
          category: 'electronics',
          sort: ProductSort.titleAsc,
          cancelToken: token,
        ),
      ).thenAnswer((_) async => page);

      final result = await repository.fetchProducts(
        limit: 10,
        skip: 0,
        query: 'Keyboard',
        category: 'electronics',
        cancelToken: token,
      );

      expect(result, same(page));

      verify(
        () => products.fetchProducts(
          limit: 10,
          skip: 0,
          query: 'Keyboard',
          category: 'electronics',
          sort: ProductSort.titleAsc,
          cancelToken: token,
        ),
      ).called(1);
    });

    test('gets product by record key', () async {
      final token = CancelToken();

      when(
        () => products.getProductByKey(productKey, cancelToken: token),
      ).thenAnswer((_) async => product);

      expect(
        await repository.getProductByKey(productKey, cancelToken: token),
        same(product),
      );
    });
  });

  group('CartsRepository - Available stock', () {
    test('returns empty stock map for an empty product list', () async {
      final stock = await repository.loadAvailableStock([]);

      expect(stock, isEmpty);

      verifyNever(
        () => products.getProductByKey(productKey, cancelToken: null),
      );
    });

    test('deduplicates keys and reads stock values', () async {
      final token = CancelToken();

      when(
        () => products.getProductByKey(productKey, cancelToken: token),
      ).thenAnswer((_) async => product);

      when(
        () => products.getProductByKey(secondProductKey, cancelToken: token),
      ).thenAnswer((_) async => secondProduct);

      final stock = await repository.loadAvailableStock(
        [productKey, secondProductKey, productKey],
        cancelToken: token,
      );

      expect(stock, {productKey: 10, secondProductKey: 8});

      verify(
        () => products.getProductByKey(productKey, cancelToken: token),
      ).called(1);

      verify(
        () => products.getProductByKey(secondProductKey, cancelToken: token),
      ).called(1);
    });

    test('reports zero stock for missing product', () async {
      when(
        () => products.getProductByKey(productKey, cancelToken: null),
      ).thenAnswer((_) async => product);

      when(
        () => products.getProductByKey(secondProductKey, cancelToken: null),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.notFound);
      });

      final stock = await repository.loadAvailableStock([
        productKey,
        secondProductKey,
      ]);

      expect(stock, {productKey: 10, secondProductKey: 0});
    });

    test('propagates network errors instead of inventing zero stock',
        () async {
      when(
        () => products.getProductByKey(productKey, cancelToken: null),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.connection);
      });

      await expectLater(
        repository.loadAvailableStock([productKey]),
        throwsA(apiError(ApiErrorType.connection)),
      );
    });

    test('propagates cancelled lookup error', () async {
      when(
        () => products.getProductByKey(productKey, cancelToken: null),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.cancelled);
      });

      await expectLater(
        repository.loadAvailableStock([productKey]),
        throwsA(apiError(ApiErrorType.cancelled)),
      );
    });

    test('rejects already cancelled non-empty stock request', () async {
      final token = CancelToken()..cancel();

      await expectLater(
        repository.loadAvailableStock([productKey], cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyNever(
        () => products.getProductByKey(productKey, cancelToken: token),
      );
    });

    test('rejects cancellation while stock load is in progress', () async {
      final token = CancelToken();
      final pending = Completer<ProductModel>();

      when(
        () => products.getProductByKey(productKey, cancelToken: token),
      ).thenAnswer((_) => pending.future);

      final request = repository.loadAvailableStock(
        [productKey],
        cancelToken: token,
      );

      final expectation = expectLater(
        request,
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      token.cancel();
      pending.complete(product);

      await expectation;
    });

    test('loads at most four products per batch', () async {
      final keys = List.generate(5, (index) => 'remote:${index + 101}');
      final blockers = List.generate(4, (_) => Completer<ProductModel>());
      final started = Completer<void>();
      final calls = <String>[];

      ProductModel fixture(int index) {
        return ProductModel(
          recordKey: keys[index],
          remoteId: index + 101,
          title: 'Product ${index + 1}',
          category: 'electronics',
          price: 10.0,
          stock: index + 1,
        );
      }

      for (var index = 0; index < keys.length; index++) {
        final key = keys[index];
        final item = fixture(index);

        when(
          () => products.getProductByKey(key, cancelToken: null),
        ).thenAnswer((_) {
          calls.add(key);

          if (calls.length == 4) {
            started.complete();
          }

          return index < 4
              ? blockers[index].future
              : Future<ProductModel>.value(item);
        });
      }

      final request = repository.loadAvailableStock(keys);

      await started.future;

      expect(calls, keys.take(4).toList());

      for (var index = 0; index < blockers.length; index++) {
        blockers[index].complete(fixture(index));
      }

      final result = await request;

      expect(calls, keys);
      expect(result, {
        for (var index = 0; index < keys.length; index++)
          keys[index]: index + 1,
      });
    });
  });

  group('CartsRepository - Totals and invoice validation', () {
    test('calculates draft totals and discount', () {
      final draft = makeDraft().copyWith(
        discount: DiscountModel.percentage(1000),
      );

      final totals = repository.calculateTotals(draft);

      expect(totals.subtotalMinor, 5000);
      expect(totals.discountMinor, 500);
      expect(totals.totalMinor, 4500);
      expect(totals.totalProducts, 1);
      expect(totals.totalQuantity, 2);
    });

    test('rejects calculating totals for another account', () {
      expect(
        () => repository.calculateTotals(makeDraft(account: 2)),
        throwsA(apiError(ApiErrorType.forbidden)),
      );
    });

    test('accepts valid saved cart for invoice', () {
      final issues = repository.validateForInvoice(
        makeDraft(id: 7),
        availableStock: {productKey: 10},
      );

      expect(issues, isEmpty);
    });

    test('requires saved draft before invoice', () {
      final issues = repository.validateForInvoice(makeDraft());

      expect(issues, contains(CartValidationIssue.draftMustBeSaved));
    });

    test('checks stock availability before invoice', () {
      final issues = repository.validateForInvoice(
        makeDraft(id: 7),
        availableStock: {productKey: 1},
      );

      expect(issues, contains(CartValidationIssue.insufficientStock));
    });

    test('rejects invoice validation for another account', () {
      expect(
        () => repository.validateForInvoice(
          makeDraft(account: 2, id: 7),
        ),
        throwsA(apiError(ApiErrorType.forbidden)),
      );
    });
  });
}
