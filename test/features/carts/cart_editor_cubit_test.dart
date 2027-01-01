import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/carts/data/dao/cart_draft_dao.dart';
import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/cart_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';
import 'package:store/features/carts/domain/cart_totals.dart';
import 'package:store/features/carts/domain/cart_validator.dart';
import 'package:store/features/carts/presentation/cubit/cart_editor_cubit.dart';
import 'package:store/features/carts/presentation/cubit/cart_editor_state.dart';
import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/users/data/models/user_model.dart';

class MockCartsRepository extends Mock implements CartsRepository {}

class MockCartModel extends Mock implements CartModel {}

void main() {
  const accountId = 1;
  const productKey = 'remote:10';
  const secondKey = 'remote:20';

  final now = DateTime.utc(2026, 1, 1);

  const customer = UserModel(
    recordKey: 'remote:5',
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
    recordKey: secondKey,
    remoteId: 20,
    title: 'Mouse',
    category: 'electronics',
    price: 10.0,
    stock: 8,
  );

  final expensiveProduct = ProductModel(
    recordKey: 'remote:30',
    remoteId: 30,
    title: 'Expensive product',
    category: 'electronics',
    price: 50000000000000.0,
    stock: 10,
  );

  final emptyDraft = CartDraftModel(
    accountId: accountId,
    createdAt: now,
    updatedAt: now,
  );

  CartDraftModel validDraft({int? id}) {
    return emptyDraft.copyWith(
      id: id,
      customerKey: customer.recordKey,
      customerName: customer.fullName,
      items: [
        CartItemModel.fromProduct(product, quantity: 2),
      ],
    );
  }

  late MockCartsRepository repository;
  late CartEditorCubit cubit;

  setUpAll(() {
    registerFallbackValue(emptyDraft);
    registerFallbackValue(CancelToken());
    registerFallbackValue(<String>[]);
    registerFallbackValue(<String, int>{});
  });

  setUp(() {
    repository = MockCartsRepository();

    when(() => repository.createDraft()).thenReturn(emptyDraft);

    when(
      () => repository.loadAvailableStock(
        any(),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => {productKey: 10, secondKey: 8});

    cubit = CartEditorCubit(repository);
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  Future<void> initializeValid() async {
    await cubit.initializeNew();
    cubit.selectCustomer(customer);
    cubit.addProduct(product, quantity: 2);
  }

  void stubSaveSuccess({int id = 42}) {
    when(
      () => repository.saveDraft(
        any(),
        availableStock: any(named: 'availableStock'),
      ),
    ).thenAnswer((invocation) async {
      final draft =
          invocation.positionalArguments.first as CartDraftModel;

      return draft.copyWith(id: id);
    });
  }

  group('CartEditorCubit - Initialization', () {
    test('starts in initial state', () {
      expect(cubit.state, const CartEditorState());
      expect(cubit.state.canEdit, isFalse);
      expect(cubit.state.canSave, isFalse);
    });

    test('initializes new empty cart without requesting stock', () async {
      final expectation = expectLater(
        cubit.stream.map((state) => state.status),
        emitsInOrder([
          CartEditorStatus.loading,
          CartEditorStatus.ready,
        ]),
      );

      await cubit.initializeNew();
      await expectation;
      expect(cubit.state.draft, emptyDraft);
      expect(cubit.state.totals, const CartTotals.empty());
      expect(cubit.state.isDirty, isFalse);
      expect(cubit.state.canEdit, isTrue);
      expect(cubit.state.canSave, isFalse);
      expect(
        cubit.state.validationIssues,
        containsAll([
          CartValidationIssue.customerRequired,
          CartValidationIssue.itemsRequired,
        ]),
      );

      verify(() => repository.createDraft()).called(1);
      verifyNever(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      );
    });

    test('loads saved cart and verifies available stock', () async {
      final saved = validDraft(id: 7);

      when(() => repository.getDraftById(7))
          .thenAnswer((_) async => saved);

      await cubit.loadDraft(7);

      expect(cubit.state.status, CartEditorStatus.ready);
      expect(cubit.state.draft, saved);
      expect(cubit.state.availableStock[productKey], 10);
      expect(cubit.state.totals!.totalMinor, 5000);
      expect(cubit.state.isCheckingStock, isFalse);
      expect(cubit.state.isDirty, isFalse);
      expect(cubit.state.canSave, isTrue);

      verify(() => repository.getDraftById(7)).called(1);
    });

    test('imports remote cart as dirty local draft', () async {
      final remote = MockCartModel();
      final imported = validDraft();

      when(
        () => repository.createDraftFromRemoteCart(
          remote,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => imported);

      await cubit.initializeFromRemoteCart(remote);

      expect(cubit.state.status, CartEditorStatus.ready);
      expect(cubit.state.draft, imported);
      expect(cubit.state.draft!.isNew, isTrue);
      expect(cubit.state.isDirty, isTrue);
      expect(cubit.state.availableStock[productKey], 10);
      expect(cubit.state.canSave, isTrue);

      verify(
        () => repository.createDraftFromRemoteCart(
          remote,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('maps missing cart error', () async {
      when(() => repository.getDraftById(99)).thenThrow(
        const ApiException(type: ApiErrorType.notFound),
      );

      await cubit.loadDraft(99);

      expect(cubit.state.status, CartEditorStatus.failure);
      expect(cubit.state.errorType, ApiErrorType.notFound);
      expect(cubit.state.canEdit, isFalse);
    });

    test('maps Dio connection error', () async {
      when(() => repository.getDraftById(99)).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/test'),
          type: DioExceptionType.connectionError,
        ),
      );

      await cubit.loadDraft(99);

      expect(cubit.state.status, CartEditorStatus.failure);
      expect(cubit.state.errorType, ApiErrorType.connection);
    });

    test('maps argument error to validation', () async {
      when(() => repository.createDraft())
          .thenThrow(ArgumentError('Invalid account'));

      await cubit.initializeNew();

      expect(cubit.state.status, CartEditorStatus.failure);
      expect(cubit.state.errorType, ApiErrorType.validation);
    });

    test('maps unexpected initialization error', () async {
      when(() => repository.createDraft())
          .thenThrow(StateError('Unexpected error'));

      await cubit.initializeNew();

      expect(cubit.state.status, CartEditorStatus.failure);
      expect(cubit.state.errorType, ApiErrorType.unknown);
    });

    test('ignores outdated cart loading response', () async {
      final first = Completer<CartDraftModel>();
      final latest = emptyDraft.copyWith(id: 2);

      when(() => repository.getDraftById(1))
          .thenAnswer((_) => first.future);

      when(() => repository.getDraftById(2))
          .thenAnswer((_) async => latest);

      final pending = cubit.loadDraft(1);
      expect(cubit.state.isLoading, isTrue);

      await cubit.loadDraft(2);
      first.complete(validDraft(id: 1));
      await pending;

      expect(cubit.state.draft, latest);
      expect(cubit.state.draft!.id, 2);
      expect(cubit.state.status, CartEditorStatus.ready);
    });

    test('ignores late load failure after closing', () async {
      final pending = Completer<CartDraftModel>();

      when(() => repository.getDraftById(1))
          .thenAnswer((_) => pending.future);

      final request = cubit.loadDraft(1);

      await cubit.close();

      pending.completeError(
        const ApiException(type: ApiErrorType.connection),
      );

      await request;
      expect(cubit.isClosed, isTrue);
    });
  });

  group('CartEditorCubit - Customer and editing restrictions', () {
    test('selects and clears customer', () async {
      await cubit.initializeNew();

      cubit.selectCustomer(customer);

      expect(cubit.state.draft!.customerKey, customer.recordKey);
      expect(cubit.state.draft!.customerName, customer.fullName);
      expect(cubit.state.isDirty, isTrue);
      expect(
        cubit.state.validationIssues,
        isNot(contains(CartValidationIssue.customerRequired)),
      );

      cubit.clearCustomer();

      expect(cubit.state.draft!.hasCustomer, isFalse);
      expect(
        cubit.state.validationIssues,
        contains(CartValidationIssue.customerRequired),
      );
    });

    test('ignores editing before initialization', () async {
      cubit.selectCustomer(customer);
      cubit.clearCustomer();
      cubit.addProduct(product);
      cubit.setQuantity(productKey, 2);
      cubit.increaseQuantity(productKey);
      cubit.decreaseQuantity(productKey);
      cubit.removeItem(productKey);
      cubit.clearItems();
      cubit.setFixedDiscount(100);
      cubit.setPercentageDiscount(1000);
      cubit.clearDiscount();
      await cubit.refreshStock();

      expect(await cubit.saveDraft(), isFalse);
      expect(cubit.state, const CartEditorState());
    });

    test('invoiced cart is read-only and does not refresh stock', () async {
      final draft = validDraft(id: 7).copyWith(
        status: CartDraftStatus.invoiced,
      );

      when(() => repository.getDraftById(7))
          .thenAnswer((_) async => draft);

      await cubit.loadDraft(7);
      final initial = cubit.state;

      expect(initial.canEdit, isFalse);
      expect(initial.canSave, isFalse);
      expect(
        initial.validationIssues,
        contains(CartValidationIssue.alreadyInvoiced),
      );

      cubit.clearCustomer();
      cubit.addProduct(secondProduct);
      cubit.setQuantity(productKey, 5);
      cubit.clearItems();
      cubit.setFixedDiscount(100);

      await cubit.refreshStock();
      expect(await cubit.saveDraft(), isFalse);
      expect(cubit.state, initial);

      verifyNever(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      );
    });
  });

  group('CartEditorCubit - Products and quantity', () {
    test('adds product and calculates totals', () async {
      await cubit.initializeNew();
      cubit.addProduct(product, quantity: 2);

      expect(cubit.state.draft!.items, hasLength(1));
      expect(cubit.state.draft!.items.single.productKey, productKey);
      expect(cubit.state.draft!.items.single.quantity, 2);
      expect(cubit.state.availableStock[productKey], 10);
      expect(cubit.state.totals!.subtotalMinor, 5000);
      expect(cubit.state.totals!.totalQuantity, 2);
      expect(cubit.state.isDirty, isTrue);
    });

    test('adding same product merges quantities into one line', () async {
      await initializeValid();
      cubit.addProduct(product, quantity: 3);

      expect(cubit.state.draft!.items, hasLength(1));
      expect(cubit.state.draft!.items.single.quantity, 5);
      expect(cubit.state.totals!.totalMinor, 12500);
      expect(cubit.state.totals!.totalProducts, 1);
    });

    test('adds multiple different products', () async {
      await initializeValid();
      cubit.addProduct(secondProduct, quantity: 3);

      expect(cubit.state.draft!.items, hasLength(2));
      expect(cubit.state.totals!.totalProducts, 2);
      expect(cubit.state.totals!.totalQuantity, 5);
      expect(cubit.state.totals!.subtotalMinor, 8000);
    });

    test('rejects zero and negative add quantities', () async {
      await cubit.initializeNew();

      for (final quantity in [0, -1]) {
        cubit.addProduct(product, quantity: quantity);
        expect(
          cubit.state.actionIssue,
          CartValidationIssue.invalidQuantity,
        );
        expect(cubit.state.draft!.items, isEmpty);
        cubit.clearActionIssue();
      }

      expect(cubit.state.actionIssue, isNull);
    });

    test('rejects add quantity greater than maximum amount', () async {
      await cubit.initializeNew();

      cubit.addProduct(
        product,
        quantity: CartItemModel.maxMinorAmount + 1,
      );

      expect(cubit.state.actionIssue, CartValidationIssue.amountTooLarge);
      expect(cubit.state.draft!.items, isEmpty);
    });

    test('rejects adding a product above available stock', () async {
      await cubit.initializeNew();
      cubit.addProduct(product, quantity: 11);

      expect(cubit.state.actionIssue, CartValidationIssue.insufficientStock);
      expect(cubit.state.draft!.items, isEmpty);
      expect(cubit.state.availableStock[productKey], 10);
    });

    test('rejects adding an out-of-stock product', () async {
      await cubit.initializeNew();

      cubit.addProduct(product.copyWith(stock: 0));

      expect(cubit.state.actionIssue, CartValidationIssue.insufficientStock);
      expect(cubit.state.draft!.items, isEmpty);
    });

    test('rejects additional quantity above stock without modifying line',
        () async {
      await initializeValid();
      cubit.addProduct(product, quantity: 9);

      expect(cubit.state.actionIssue, CartValidationIssue.insufficientStock);
      expect(cubit.state.draft!.items.single.quantity, 2);
      expect(cubit.state.totals!.totalMinor, 5000);
    });

    test('changes quantity and recalculates total', () async {
      await initializeValid();
      cubit.setQuantity(productKey, 4);

      expect(cubit.state.draft!.items.single.quantity, 4);
      expect(cubit.state.totals!.totalMinor, 10000);
      expect(cubit.state.canSave, isTrue);
    });

    test('records insufficient stock when setting quantity above stock',
        () async {
      await initializeValid();
      cubit.setQuantity(productKey, 11);

      // The editor allows this edit but validation blocks saving.
      expect(cubit.state.draft!.items.single.quantity, 11);
      expect(cubit.state.validationIssues,
          contains(CartValidationIssue.insufficientStock));
      expect(cubit.state.canSave, isFalse);

      cubit.setQuantity(productKey, 10);

      expect(cubit.state.canSave, isTrue);
      expect(cubit.state.validationIssues, isEmpty);
    });

    test('rejects invalid quantities without changing current line', () async {
      await initializeValid();

      for (final quantity in [0, -1]) {
        cubit.setQuantity(productKey, quantity);

        expect(cubit.state.actionIssue, CartValidationIssue.invalidQuantity);
        expect(cubit.state.draft!.items.single.quantity, 2);
        cubit.clearActionIssue();
      }

      cubit.setQuantity(productKey, CartItemModel.maxMinorAmount + 1);

      expect(cubit.state.actionIssue, CartValidationIssue.amountTooLarge);
      expect(cubit.state.draft!.items.single.quantity, 2);
    });

    test('ignores unknown product key and unchanged quantity', () async {
      await initializeValid();
      final previous = cubit.state;

      cubit.setQuantity('remote:999', 2);
      cubit.setQuantity(productKey, 2);
      cubit.increaseQuantity('remote:999');
      cubit.decreaseQuantity('remote:999');
      cubit.removeItem('remote:999');

      expect(cubit.state, same(previous));
    });

    test('increases and decreases quantity without going below one', () async {
      await initializeValid();

      cubit.increaseQuantity(productKey);
      expect(cubit.state.draft!.items.single.quantity, 3);

      cubit.decreaseQuantity(productKey);
      cubit.decreaseQuantity(productKey);

      expect(cubit.state.draft!.items.single.quantity, 1);
      final previous = cubit.state;

      cubit.decreaseQuantity(productKey);

      expect(cubit.state, same(previous));
      expect(cubit.state.totals!.totalMinor, 2500);
    });

    test('rejects overflow in newly added line amount', () async {
      await cubit.initializeNew();
      cubit.addProduct(expensiveProduct, quantity: 2);

      expect(cubit.state.actionIssue, CartValidationIssue.amountTooLarge);
      expect(cubit.state.draft!.items, isEmpty);
    });

    test('rejects overflow when updating a line amount', () async {
      await cubit.initializeNew();
      cubit.addProduct(expensiveProduct);

      cubit.setQuantity(expensiveProduct.recordKey, 2);

      expect(cubit.state.actionIssue, CartValidationIssue.amountTooLarge);
      expect(cubit.state.draft!.items.single.quantity, 1);
    });

    test('reports subtotal overflow and clears unusable totals', () async {
      final otherExpensiveProduct = ProductModel(
        recordKey: 'remote:31',
        remoteId: 31,
        title: 'Second expensive product',
        category: 'electronics',
        price: 50000000000000.0,
        stock: 10,
      );

      await cubit.initializeNew();
      cubit.selectCustomer(customer);
      cubit.addProduct(expensiveProduct);

      expect(cubit.state.totals, isNotNull);

      cubit.addProduct(otherExpensiveProduct);

      expect(cubit.state.draft!.items, hasLength(2));
      expect(cubit.state.totals, isNull);
      expect(
        cubit.state.validationIssues,
        contains(CartValidationIssue.amountTooLarge),
      );
      expect(cubit.state.canSave, isFalse);

      cubit.removeItem(otherExpensiveProduct.recordKey);

      expect(cubit.state.totals, isNotNull);
      expect(cubit.state.canSave, isTrue);
    });

    test('removes product, stock entry and corresponding amount', () async {
      await initializeValid();
      cubit.addProduct(secondProduct, quantity: 3);
      cubit.removeItem(productKey);

      expect(cubit.state.draft!.items.single.productKey, secondKey);
      expect(cubit.state.availableStock.containsKey(productKey), isFalse);
      expect(cubit.state.totals!.totalMinor, 3000);
    });

    test('clears items, stock, discount and totals', () async {
      await initializeValid();
      cubit.setFixedDiscount(100);
      cubit.clearItems();

      expect(cubit.state.draft!.items, isEmpty);
      expect(cubit.state.availableStock, isEmpty);
      expect(cubit.state.draft!.discount, const DiscountModel.none());
      expect(cubit.state.totals, const CartTotals.empty());
      expect(
        cubit.state.validationIssues,
        contains(CartValidationIssue.itemsRequired),
      );
      expect(cubit.state.canSave, isFalse);
    });
  });

  group('CartEditorCubit - Discounts', () {
    test('applies fixed and percentage discounts and clears discount',
        () async {
      await initializeValid();
      cubit.setFixedDiscount(1000);

      expect(cubit.state.totals!.discountMinor, 1000);
      expect(cubit.state.totals!.totalMinor, 4000);

      cubit.setPercentageDiscount(1000);

      expect(cubit.state.draft!.discount.type, DiscountType.percentage);
      expect(cubit.state.totals!.discountMinor, 500);
      expect(cubit.state.totals!.totalMinor, 4500);

      cubit.clearDiscount();

      expect(cubit.state.draft!.discount, const DiscountModel.none());
      expect(cubit.state.totals!.discountMinor, 0);
      expect(cubit.state.totals!.totalMinor, 5000);
    });

    test('applies one hundred percent discount', () async {
      await initializeValid();
      cubit.setPercentageDiscount(10000);

      expect(cubit.state.totals!.discountMinor, 5000);
      expect(cubit.state.totals!.totalMinor, 0);
    });

    test('rejects negative fixed discount and invalid percentages', () async {
      await initializeValid();
      cubit.setFixedDiscount(100);

      final originalDiscount = cubit.state.draft!.discount;

      cubit.setFixedDiscount(-1);

      expect(cubit.state.actionIssue, CartValidationIssue.invalidDiscount);
      expect(cubit.state.draft!.discount, originalDiscount);

      cubit.clearActionIssue();
      cubit.setPercentageDiscount(-1);

      expect(cubit.state.actionIssue, CartValidationIssue.invalidDiscount);
      expect(cubit.state.draft!.discount, originalDiscount);

      cubit.clearActionIssue();
      cubit.setPercentageDiscount(10001);

      expect(cubit.state.actionIssue, CartValidationIssue.invalidDiscount);
      expect(cubit.state.draft!.discount, originalDiscount);

      cubit.setPercentageDiscount(500);

      expect(cubit.state.actionIssue, isNull);
      expect(cubit.state.totals!.discountMinor, 250);
    });
  });

  group('CartEditorCubit - Stock refresh', () {
    test('refreshes empty cart without repository request', () async {
      await cubit.initializeNew();
      await cubit.refreshStock();

      expect(cubit.state.availableStock, isEmpty);
      expect(cubit.state.isCheckingStock, isFalse);
      expect(cubit.state.stockErrorType, isNull);

      verifyNever(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      );
    });

    test('refreshes stock and revalidates quantities', () async {
      await initializeValid();

      when(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) async {
        final keys = invocation.positionalArguments.first as Iterable<String>;
        expect(keys, [productKey]);
        return {productKey: 1};
      });

      await cubit.refreshStock();

      expect(cubit.state.availableStock[productKey], 1);
      expect(cubit.state.isCheckingStock, isFalse);
      expect(
        cubit.state.validationIssues,
        contains(CartValidationIssue.insufficientStock),
      );
      expect(cubit.state.canSave, isFalse);
    });

    test('keeps previous stock on failure and clears error after retry',
        () async {
      await initializeValid();

      when(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenThrow(const ApiException(type: ApiErrorType.timeout));

      await cubit.refreshStock();

      expect(cubit.state.status, CartEditorStatus.ready);
      expect(cubit.state.stockErrorType, ApiErrorType.timeout);
      expect(cubit.state.isCheckingStock, isFalse);
      expect(cubit.state.availableStock[productKey], 10);

      when(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => {productKey: 9});

      await cubit.refreshStock();

      expect(cubit.state.stockErrorType, isNull);
      expect(cubit.state.availableStock[productKey], 9);
    });

    test('blocks save during stock refresh', () async {
      await initializeValid();
      final pending = Completer<Map<String, int>>();

      when(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) => pending.future);

      final request = cubit.refreshStock();

      expect(cubit.state.isCheckingStock, isTrue);
      expect(cubit.state.canSave, isFalse);
      expect(await cubit.saveDraft(), isFalse);

      verifyNever(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      );

      pending.complete({productKey: 10});
      await request;

      expect(cubit.state.isCheckingStock, isFalse);
      expect(cubit.state.canSave, isTrue);
    });

    test('product mutation cancels pending stock request', () async {
      await initializeValid();

      final pending = Completer<Map<String, int>>();
      late CancelToken token;

      when(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.refreshStock();

      cubit.setQuantity(productKey, 3);

      expect(token.isCancelled, isTrue);
      expect(cubit.state.isCheckingStock, isFalse);

      pending.complete({productKey: 0});

      await request;

      expect(cubit.state.draft!.items.single.quantity, 3);
      expect(cubit.state.availableStock[productKey], 10);
      expect(cubit.state.canSave, isTrue);
    });

    test('ignores older stock response after newer refresh', () async {
      await initializeValid();

      final first = Completer<Map<String, int>>();
      final second = Completer<Map<String, int>>();
      final tokens = <CancelToken>[];

      when(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        tokens.add(
          invocation.namedArguments[#cancelToken] as CancelToken,
        );

        return tokens.length == 1 ? first.future : second.future;
      });

      final oldRequest = cubit.refreshStock();
      final newRequest = cubit.refreshStock();

      expect(tokens.first.isCancelled, isTrue);
      expect(tokens.last.isCancelled, isFalse);

      second.complete({productKey: 9});
      await newRequest;

      first.complete({productKey: 0});
      await oldRequest;

      expect(cubit.state.availableStock[productKey], 9);
      expect(cubit.state.canSave, isTrue);
    });

    test('closing cubit cancels stock request and ignores late result',
        () async {
      await initializeValid();
      final pending = Completer<Map<String, int>>();
      late CancelToken token;

      when(
        () => repository.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.refreshStock();
      await cubit.close();

      expect(token.isCancelled, isTrue);

      pending.complete({productKey: 8});
      await request;

      expect(cubit.isClosed, isTrue);
    });
  });

  group('CartEditorCubit - Save draft', () {
    test('rejects invalid cart without calling repository', () async {
      await cubit.initializeNew();

      expect(await cubit.saveDraft(), isFalse);
      expect(cubit.state.saveStatus, CartSaveStatus.failure);
      expect(cubit.state.saveErrorType, ApiErrorType.validation);

      expect(
        cubit.state.validationIssues,
        containsAll([
          CartValidationIssue.customerRequired,
          CartValidationIssue.itemsRequired,
        ]),
      );

      verifyNever(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      );
    });

    test('saves valid cart with stock and clears dirty flag', () async {
      await initializeValid();
      cubit.setFixedDiscount(1000);

      stubSaveSuccess();

      expect(await cubit.saveDraft(), isTrue);

      expect(cubit.state.isSaved, isTrue);
      expect(cubit.state.isDirty, isFalse);
      expect(cubit.state.draft!.id, 42);
      expect(cubit.state.totals!.totalMinor, 4000);
      expect(cubit.state.saveErrorType, isNull);

      final captured = verify(
        () => repository.saveDraft(
          captureAny(),
          availableStock: captureAny(named: 'availableStock'),
        ),
      ).captured;

      final submitted = captured[0] as CartDraftModel;

      expect(submitted.accountId, accountId);
      expect(submitted.customerKey, customer.recordKey);
      expect(submitted.items.single.quantity, 2);
      expect(submitted.discount, DiscountModel.fixed(1000));
      expect(captured[1], {productKey: 10});

      cubit.increaseQuantity(productKey);
      expect(cubit.state.saveStatus, CartSaveStatus.idle);
      expect(cubit.state.isDirty, isTrue);
    });

    test('blocks editing, loading and duplicate save while saving', () async {
      await initializeValid();

      final original = cubit.state.draft!;
      final pending = Completer<CartDraftModel>();

      when(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      ).thenAnswer((_) => pending.future);

      final request = cubit.saveDraft();

      expect(cubit.state.isSaving, isTrue);
      expect(cubit.state.canEdit, isFalse);
      expect(cubit.state.canSave, isFalse);

      cubit.clearCustomer();
      cubit.increaseQuantity(productKey);
      cubit.setFixedDiscount(100);
      await cubit.initializeNew();

      expect(await cubit.saveDraft(), isFalse);
      expect(cubit.state.draft, original);

      pending.complete(original.copyWith(id: 10));

      expect(await request, isTrue);
      expect(cubit.state.isSaved, isTrue);
      expect(cubit.state.draft!.id, 10);

      verify(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      ).called(1);

      verify(() => repository.createDraft()).called(1);
    });

    test('handles validation error from repository', () async {
      await initializeValid();

      when(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      ).thenThrow(
        CartDraftValidationException([
          CartValidationIssue.insufficientStock,
        ]),
      );

      expect(await cubit.saveDraft(), isFalse);
      expect(cubit.state.saveStatus, CartSaveStatus.failure);
      expect(cubit.state.saveErrorType, ApiErrorType.validation);
      expect(cubit.state.validationIssues, [
        CartValidationIssue.insufficientStock,
      ]);
      expect(cubit.state.isDirty, isTrue);
    });

    test('handles API save failure and retries successfully', () async {
      await initializeValid();

      when(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      ).thenThrow(const ApiException(type: ApiErrorType.connection));

      expect(await cubit.saveDraft(), isFalse);
      expect(cubit.state.saveStatus, CartSaveStatus.failure);
      expect(cubit.state.saveErrorType, ApiErrorType.connection);
      expect(cubit.state.isDirty, isTrue);
      expect(cubit.state.canEdit, isTrue);

      stubSaveSuccess();

      expect(await cubit.saveDraft(), isTrue);
      expect(cubit.state.isSaved, isTrue);
      expect(cubit.state.saveErrorType, isNull);
      expect(cubit.state.isDirty, isFalse);
    });

    test('handles unexpected save error', () async {
      await initializeValid();

      when(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      ).thenThrow(StateError('Database unavailable'));

      expect(await cubit.saveDraft(), isFalse);
      expect(cubit.state.saveStatus, CartSaveStatus.failure);
      expect(cubit.state.saveErrorType, ApiErrorType.unknown);
    });

    test('ignores late save response after closing cubit', () async {
      await initializeValid();

      final current = cubit.state.draft!;
      final pending = Completer<CartDraftModel>();

      when(
        () => repository.saveDraft(
          any(),
          availableStock: any(named: 'availableStock'),
        ),
      ).thenAnswer((_) => pending.future);

      final request = cubit.saveDraft();
      await cubit.close();

      pending.complete(current.copyWith(id: 20));

      expect(await request, isFalse);
      expect(cubit.isClosed, isTrue);
    });
  });

  group('CartEditorState - Immutability', () {
    test('copyWith protects collections from external mutation', () {
      final stock = <String, int>{productKey: 10};
      final issues = <CartValidationIssue>[
        CartValidationIssue.insufficientStock,
      ];

      final state = const CartEditorState().copyWith(
        availableStock: stock,
        validationIssues: issues,
      );

      stock.clear();
      issues.clear();

      expect(state.availableStock, {productKey: 10});
      expect(state.validationIssues, [
        CartValidationIssue.insufficientStock,
      ]);

      expect(
        () => state.availableStock[productKey] = 1,
        throwsUnsupportedError,
      );
      expect(
        () => state.validationIssues.clear(),
        throwsUnsupportedError,
      );
    });

    test('copyWith clears totals and all error fields', () {
      final state = const CartEditorState(
        totals: CartTotals.empty(),
        actionIssue: CartValidationIssue.invalidDiscount,
        errorType: ApiErrorType.unknown,
        saveErrorType: ApiErrorType.validation,
        stockErrorType: ApiErrorType.timeout,
      );

      final updated = state.copyWith(
        clearTotals: true,
        clearActionIssue: true,
        clearError: true,
        clearSaveError: true,
        clearStockError: true,
      );

      expect(updated, const CartEditorState());
    });
  });
}
