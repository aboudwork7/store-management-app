import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/carts/data/models/cart_draft_model.dart';
import 'package:store/features/carts/data/models/cart_item_model.dart';
import 'package:store/features/carts/data/models/discount_model.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';
import 'package:store/features/carts/domain/cart_validator.dart';
import 'package:store/features/invoices/data/dao/invoice_dao.dart';
import 'package:store/features/invoices/data/models/invoice_item_model.dart';
import 'package:store/features/invoices/data/models/invoice_model.dart';
import 'package:store/features/invoices/data/repositories/invoices_repository.dart';
import 'package:store/features/invoices/domain/invoice_generator.dart';
import 'package:store/features/users/data/models/address_model.dart';
import 'package:store/features/users/data/models/user_model.dart';

class MockInvoiceDao extends Mock implements InvoiceDao {}

class MockCartsRepository extends Mock implements CartsRepository {}

void main() {
  const accountId = 1;
  const cartId = 7;
  const invoiceId = 11;
  const customerKey = 'remote:5';
  const productKey = 'remote:10';

  final now = DateTime.utc(2026, 1, 1);

  const customer = UserModel(
    recordKey: customerKey,
    remoteId: 5,
    firstName: 'Ahmed',
    lastName: 'Ali',
    email: 'ahmed@example.com',
    phone: '123456789',
    address: AddressModel(
      street: 'Main Street',
      city: 'Sanaa',
      state: 'Sanaa',
      postalCode: '10001',
      country: 'Yemen',
    ),
  );

  final item = CartItemModel(
    productKey: productKey,
    productName: 'Keyboard',
    unitPriceMinor: 2500,
    quantity: 2,
  );

  CartDraftModel makeDraft({
    int account = accountId,
    bool empty = false,
    CartDraftStatus status = CartDraftStatus.draft,
  }) {
    return CartDraftModel(
      id: cartId,
      accountId: account,
      customerKey: empty ? '' : customerKey,
      customerName: empty ? '' : customer.fullName,
      discount: empty
          ? const DiscountModel.none()
          : DiscountModel.fixed(500),
      status: status,
      items: empty ? const [] : [item],
      createdAt: now,
      updatedAt: now,
    );
  }

  final draft = makeDraft();

  final invoice = InvoiceModel(
    id: invoiceId,
    accountId: accountId,
    sourceCartId: cartId,
    invoiceNumber: 'INV-1-000007',
    customerKey: customerKey,
    customerName: customer.fullName,
    subtotalMinor: 5000,
    discountMinor: 500,
    totalMinor: 4500,
    createdAt: now,
    items: [InvoiceItemModel.fromCartItem(item)],
  );

  const stock = <String, int>{productKey: 10};

  Matcher apiError(ApiErrorType type) {
    return isA<ApiException>().having(
      (error) => error.type,
      'type',
      type,
    );
  }

  Matcher daoError(InvoiceDaoError type) {
    return isA<InvoiceDaoException>().having(
      (error) => error.type,
      'type',
      type,
    );
  }

  Matcher generationError(
    InvoiceGenerationError type, {
    CartValidationIssue? issue,
  }) {
    final matcher = isA<InvoiceGenerationException>().having(
      (error) => error.type,
      'type',
      type,
    );

    return issue == null
        ? matcher
        : matcher.having(
            (error) => error.issues,
            'issues',
            contains(issue),
          );
  }

  late MockInvoiceDao dao;
  late MockCartsRepository carts;
  late InvoicesRepository repository;

  setUpAll(() {
    registerFallbackValue(draft);
    registerFallbackValue(CancelToken());
    registerFallbackValue(<String>[]);
    registerFallbackValue(<String, int>{});
    registerFallbackValue(<String, Object?>{});
  });

  setUp(() {
    dao = MockInvoiceDao();
    carts = MockCartsRepository();

    when(() => carts.accountId).thenReturn(accountId);

    repository = InvoicesRepository(
      dao,
      carts,
      accountId: accountId,
    );

    when(
      () => dao.getBySourceCartId(
        accountId: accountId,
        sourceCartId: cartId,
      ),
    ).thenAnswer((_) async => null);

    when(
      () => carts.getDraftById(cartId),
    ).thenAnswer((_) async => draft);

    when(
      () => carts.validateForInvoice(
        any(),
        availableStock: any(named: 'availableStock'),
      ),
    ).thenAnswer((invocation) {
      final value = invocation.positionalArguments.first as CartDraftModel;
      final availableStock =
          invocation.namedArguments[#availableStock] as Map<String, int>?;

      return CartValidator.validateForInvoice(
        value,
        availableStock: availableStock,
      );
    });

    when(
      () => carts.getCustomerByKey(
        customerKey,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => customer);

    when(
      () => carts.loadAvailableStock(
        any(),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => stock);

    when(
      () => dao.createFromCart(
        accountId: accountId,
        expectedDraft: any(named: 'expectedDraft'),
        availableStock: any(named: 'availableStock'),
        customerSnapshot: any(named: 'customerSnapshot'),
      ),
    ).thenAnswer((_) async => invoice);
  });

  void verifyNoCreation() {
    verifyNever(
      () => dao.createFromCart(
        accountId: accountId,
        expectedDraft: any(named: 'expectedDraft'),
        availableStock: any(named: 'availableStock'),
        customerSnapshot: any(named: 'customerSnapshot'),
      ),
    );
  }

  void verifyNoCustomerLookup() {
    verifyNever(
      () => carts.getCustomerByKey(
        customerKey,
        cancelToken: any(named: 'cancelToken'),
      ),
    );
  }

  void verifyNoStockLookup() {
    verifyNever(
      () => carts.loadAvailableStock(
        any(),
        cancelToken: any(named: 'cancelToken'),
      ),
    );
  }

  group('InvoicesRepository - Account configuration', () {
    test('accepts matching positive account ID', () {
      expect(repository.accountId, accountId);
    });

    test('rejects zero or negative account ID', () {
      for (final invalidAccount in [0, -1]) {
        expect(
          () => InvoicesRepository(
            dao,
            carts,
            accountId: invalidAccount,
          ),
          throwsArgumentError,
        );
      }
    });

    test('rejects mismatched carts repository account', () {
      when(() => carts.accountId).thenReturn(2);

      expect(
        () => InvoicesRepository(
          dao,
          carts,
          accountId: accountId,
        ),
        throwsArgumentError,
      );
    });
  });

  group('InvoicesRepository - Invoice lookup', () {
    test('loads all invoices for current account', () async {
      final invoices = [invoice];

      when(
        () => dao.getAll(
          accountId: accountId,
          status: null,
          query: '',
          fromInclusive: null,
          toExclusive: null,
        ),
      ).thenAnswer((_) async => invoices);

      expect(await repository.getInvoices(), same(invoices));

      verify(
        () => dao.getAll(
          accountId: accountId,
          status: null,
          query: '',
          fromInclusive: null,
          toExclusive: null,
        ),
      ).called(1);
    });

    test('forwards invoice filters and date range', () async {
      final start = DateTime.utc(2026, 1, 1);
      final end = DateTime.utc(2026, 2, 1);
      final approved = invoice.copyWith(
        status: InvoiceStatus.approved,
      );

      when(
        () => dao.getAll(
          accountId: accountId,
          status: InvoiceStatus.approved,
          query: 'Ahmed',
          fromInclusive: start,
          toExclusive: end,
        ),
      ).thenAnswer((_) async => [approved]);

      final result = await repository.getInvoices(
        status: InvoiceStatus.approved,
        query: 'Ahmed',
        fromInclusive: start,
        toExclusive: end,
      );

      expect(result, [approved]);

      verify(
        () => dao.getAll(
          accountId: accountId,
          status: InvoiceStatus.approved,
          query: 'Ahmed',
          fromInclusive: start,
          toExclusive: end,
        ),
      ).called(1);
    });

    test('returns empty invoice list', () async {
      when(
        () => dao.getAll(
          accountId: accountId,
          status: null,
          query: '',
          fromInclusive: null,
          toExclusive: null,
        ),
      ).thenAnswer((_) async => <InvoiceModel>[]);

      expect(await repository.getInvoices(), isEmpty);
    });

    test('loads invoice details by ID and current account', () async {
      when(
        () => dao.getById(
          accountId: accountId,
          invoiceId: invoiceId,
        ),
      ).thenAnswer((_) async => invoice);

      expect(await repository.getInvoiceById(invoiceId), same(invoice));

      verify(
        () => dao.getById(
          accountId: accountId,
          invoiceId: invoiceId,
        ),
      ).called(1);
    });

    test('reports missing invoice', () async {
      when(
        () => dao.getById(
          accountId: accountId,
          invoiceId: 99,
        ),
      ).thenAnswer((_) async => null);

      await expectLater(
        repository.getInvoiceById(99),
        throwsA(daoError(InvoiceDaoError.invoiceNotFound)),
      );
    });

    test('finds invoice by source cart for current account', () async {
      when(
        () => dao.getBySourceCartId(
          accountId: accountId,
          sourceCartId: cartId,
        ),
      ).thenAnswer((_) async => invoice);

      expect(await repository.getInvoiceByCartId(cartId), same(invoice));
    });

    test('returns null when source cart has no invoice', () async {
      expect(await repository.getInvoiceByCartId(cartId), isNull);
    });
  });

  group('InvoicesRepository - Create invoice', () {
    test('rejects invalid source cart ID before database access', () async {
      for (final invalidId in [0, -1]) {
        await expectLater(
          repository.createInvoiceFromCart(invalidId),
          throwsA(daoError(InvoiceDaoError.invalidCart)),
        );
      }

      verifyZeroInteractions(dao);
      verifyNever(() => carts.getDraftById(cartId));
    });

    test('rejects duplicate invoice before loading cart', () async {
      when(
        () => dao.getBySourceCartId(
          accountId: accountId,
          sourceCartId: cartId,
        ),
      ).thenAnswer((_) async => invoice);

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(daoError(InvoiceDaoError.alreadyInvoiced)),
      );

      verifyNever(() => carts.getDraftById(cartId));
      verifyNoCreation();
    });

    test('rejects cart belonging to another account', () async {
      when(
        () => carts.getDraftById(cartId),
      ).thenAnswer((_) async => makeDraft(account: 2));

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(daoError(InvoiceDaoError.invalidAccount)),
      );

      verifyNoCustomerLookup();
      verifyNoCreation();
    });

    test('rejects cart already marked as invoiced', () async {
      when(
        () => carts.getDraftById(cartId),
      ).thenAnswer(
        (_) async => makeDraft(status: CartDraftStatus.invoiced),
      );

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(daoError(InvoiceDaoError.alreadyInvoiced)),
      );

      verifyNoCustomerLookup();
      verifyNoCreation();
    });

    test('propagates missing cart error', () async {
      when(
        () => carts.getDraftById(cartId),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.notFound);
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(apiError(ApiErrorType.notFound)),
      );

      verifyNoCustomerLookup();
      verifyNoCreation();
    });

    test('rejects empty cart before requesting customer and stock', () async {
      when(
        () => carts.getDraftById(cartId),
      ).thenAnswer((_) async => makeDraft(empty: true));

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(
          generationError(
            InvoiceGenerationError.invalidCart,
            issue: CartValidationIssue.itemsRequired,
          ),
        ),
      );

      verifyNoCustomerLookup();
      verifyNoStockLookup();
      verifyNoCreation();
    });

    test('rejects customer response with unexpected record key', () async {
      const otherCustomer = UserModel(
        recordKey: 'remote:99',
        remoteId: 99,
        firstName: 'Other',
        lastName: 'Customer',
        email: 'other@example.com',
      );

      when(
        () => carts.getCustomerByKey(
          customerKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => otherCustomer);

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(apiError(ApiErrorType.validation)),
      );

      verifyNoStockLookup();
      verifyNoCreation();
    });

    test('propagates missing customer error', () async {
      when(
        () => carts.getCustomerByKey(
          customerKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.notFound);
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(apiError(ApiErrorType.notFound)),
      );

      verifyNoStockLookup();
      verifyNoCreation();
    });

    test('rejects insufficient stock after refresh', () async {
      when(
        () => carts.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => {productKey: 1});

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(
          generationError(
            InvoiceGenerationError.invalidCart,
            issue: CartValidationIssue.insufficientStock,
          ),
        ),
      );

      verifyNoCreation();
    });

    test('rejects invoice when product stock is missing', () async {
      when(
        () => carts.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => <String, int>{});

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(generationError(InvoiceGenerationError.stockNotVerified)),
      );

      verifyNoCreation();
    });

    test('rejects negative stock through cart validation', () async {
      when(
        () => carts.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => {productKey: -1});

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(
          generationError(
            InvoiceGenerationError.invalidCart,
            issue: CartValidationIssue.insufficientStock,
          ),
        ),
      );

      verifyNoCreation();
    });

    test('propagates stock lookup failure', () async {
      when(
        () => carts.loadAvailableStock(
          any(),
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async {
        throw const ApiException(type: ApiErrorType.connection);
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(apiError(ApiErrorType.connection)),
      );

      verifyNoCreation();
    });

    test('creates invoice with verified stock and full customer snapshot',
        () async {
      final token = CancelToken();

      final result = await repository.createInvoiceFromCart(
        cartId,
        cancelToken: token,
      );

      expect(result, same(invoice));

      final validationCalls = verify(
        () => carts.validateForInvoice(
          draft,
          availableStock: captureAny(named: 'availableStock'),
        ),
      );

      validationCalls.called(2);
      expect(validationCalls.captured, [null, stock]);

      verify(
        () => carts.getCustomerByKey(customerKey, cancelToken: token),
      ).called(1);

      final keys = verify(
        () => carts.loadAvailableStock(
          captureAny(),
          cancelToken: token,
        ),
      ).captured.single as Iterable<String>;

      expect(keys, [productKey]);

      final captured = verify(
        () => dao.createFromCart(
          accountId: accountId,
          expectedDraft: draft,
          availableStock: stock,
          customerSnapshot: captureAny(named: 'customerSnapshot'),
        ),
      ).captured.single as Map<String, Object?>;

      expect(captured, {
        'customer_key': customerKey,
        'customer_name': 'Ahmed Ali',
        'first_name': 'Ahmed',
        'last_name': 'Ali',
        'email': 'ahmed@example.com',
        'phone': '123456789',
        'address': {
          'street': 'Main Street',
          'city': 'Sanaa',
          'state': 'Sanaa',
          'postal_code': '10001',
          'country': 'Yemen',
        },
      });

      expect(result.totalMinor, 4500);
      expect(result.sourceCartId, cartId);
    });

    test('preserves customer snapshot when address is empty', () async {
      const noAddressCustomer = UserModel(
        recordKey: customerKey,
        remoteId: 5,
        firstName: 'Ahmed',
        lastName: 'Ali',
        email: 'ahmed@example.com',
      );

      when(
        () => carts.getCustomerByKey(
          customerKey,
          cancelToken: any(named: 'cancelToken'),
        ),
      ).thenAnswer((_) async => noAddressCustomer);

      await repository.createInvoiceFromCart(cartId);

      final snapshot = verify(
        () => dao.createFromCart(
          accountId: accountId,
          expectedDraft: draft,
          availableStock: stock,
          customerSnapshot: captureAny(named: 'customerSnapshot'),
        ),
      ).captured.single as Map<String, Object?>;

      expect(snapshot['address'], {
        'street': '',
        'city': '',
        'state': '',
        'postal_code': '',
        'country': '',
      });
      expect(snapshot['phone'], '');
    });

    test('propagates atomic DAO cart-changed error', () async {
      when(
        () => dao.createFromCart(
          accountId: accountId,
          expectedDraft: any(named: 'expectedDraft'),
          availableStock: any(named: 'availableStock'),
          customerSnapshot: any(named: 'customerSnapshot'),
        ),
      ).thenAnswer((_) async {
        throw const InvoiceDaoException(InvoiceDaoError.cartChanged);
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(daoError(InvoiceDaoError.cartChanged)),
      );
    });

    test('propagates duplicate invoice reported by atomic DAO', () async {
      when(
        () => dao.createFromCart(
          accountId: accountId,
          expectedDraft: any(named: 'expectedDraft'),
          availableStock: any(named: 'availableStock'),
          customerSnapshot: any(named: 'customerSnapshot'),
        ),
      ).thenAnswer((_) async {
        throw const InvoiceDaoException(InvoiceDaoError.alreadyInvoiced);
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId),
        throwsA(daoError(InvoiceDaoError.alreadyInvoiced)),
      );
    });
  });

  group('InvoicesRepository - Cancellation', () {
    test('rejects cancelled request before loading invoice or cart', () async {
      final token = CancelToken()..cancel();

      await expectLater(
        repository.createInvoiceFromCart(cartId, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyZeroInteractions(dao);
      verifyNever(() => carts.getDraftById(cartId));
    });

    test('stops after duplicate check if request was cancelled', () async {
      final token = CancelToken();

      when(
        () => dao.getBySourceCartId(
          accountId: accountId,
          sourceCartId: cartId,
        ),
      ).thenAnswer((_) async {
        token.cancel();
        return null;
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyNever(() => carts.getDraftById(cartId));
      verifyNoCreation();
    });

    test('stops after loading cart if request was cancelled', () async {
      final token = CancelToken();

      when(
        () => carts.getDraftById(cartId),
      ).thenAnswer((_) async {
        token.cancel();
        return draft;
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyNoCustomerLookup();
      verifyNoCreation();
    });

    test('stops after loading customer if request was cancelled', () async {
      final token = CancelToken();

      when(
        () => carts.getCustomerByKey(customerKey, cancelToken: token),
      ).thenAnswer((_) async {
        token.cancel();
        return customer;
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyNoStockLookup();
      verifyNoCreation();
    });

    test('stops after refreshing stock if request was cancelled', () async {
      final token = CancelToken();

      when(
        () => carts.loadAvailableStock(any(), cancelToken: token),
      ).thenAnswer((_) async {
        token.cancel();
        return stock;
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyNoCreation();
    });

    test('checks cancellation immediately before atomic creation', () async {
      final token = CancelToken();

      when(
        () => carts.validateForInvoice(
          draft,
          availableStock: stock,
        ),
      ).thenAnswer((_) {
        token.cancel();
        return <CartValidationIssue>[];
      });

      await expectLater(
        repository.createInvoiceFromCart(cartId, cancelToken: token),
        throwsA(apiError(ApiErrorType.cancelled)),
      );

      verifyNoCreation();
    });
  });

  group('InvoicesRepository - Status operations', () {
    test('approves invoice for current account', () async {
      final approved = invoice.copyWith(status: InvoiceStatus.approved);

      when(
        () => dao.approveInvoice(
          accountId: accountId,
          invoiceId: invoiceId,
        ),
      ).thenAnswer((_) async => approved);

      final result = await repository.approveInvoice(invoiceId);

      expect(result, same(approved));
      expect(result.isApproved, isTrue);

      verify(
        () => dao.approveInvoice(
          accountId: accountId,
          invoiceId: invoiceId,
        ),
      ).called(1);
    });

    test('cancels invoice for current account', () async {
      final cancelled = invoice.copyWith(status: InvoiceStatus.cancelled);

      when(
        () => dao.cancelInvoice(
          accountId: accountId,
          invoiceId: invoiceId,
        ),
      ).thenAnswer((_) async => cancelled);

      final result = await repository.cancelInvoice(invoiceId);

      expect(result, same(cancelled));
      expect(result.isCancelled, isTrue);

      verify(
        () => dao.cancelInvoice(
          accountId: accountId,
          invoiceId: invoiceId,
        ),
      ).called(1);
    });

    test('forwards requested invoice status to DAO', () async {
      final approved = invoice.copyWith(status: InvoiceStatus.approved);

      when(
        () => dao.changeStatus(
          accountId: accountId,
          invoiceId: invoiceId,
          status: InvoiceStatus.approved,
        ),
      ).thenAnswer((_) async => approved);

      expect(
        await repository.changeInvoiceStatus(
          invoiceId,
          InvoiceStatus.approved,
        ),
        same(approved),
      );

      verify(
        () => dao.changeStatus(
          accountId: accountId,
          invoiceId: invoiceId,
          status: InvoiceStatus.approved,
        ),
      ).called(1);
    });

    test('propagates invalid invoice status transition', () async {
      when(
        () => dao.changeStatus(
          accountId: accountId,
          invoiceId: invoiceId,
          status: InvoiceStatus.draft,
        ),
      ).thenAnswer((_) async {
        throw const InvoiceDaoException(
          InvoiceDaoError.invalidStatusTransition,
        );
      });

      await expectLater(
        repository.changeInvoiceStatus(invoiceId, InvoiceStatus.draft),
        throwsA(daoError(InvoiceDaoError.invalidStatusTransition)),
      );
    });

    test('propagates missing invoice on approval', () async {
      when(
        () => dao.approveInvoice(
          accountId: accountId,
          invoiceId: 99,
        ),
      ).thenAnswer((_) async {
        throw const InvoiceDaoException(InvoiceDaoError.invoiceNotFound);
      });

      await expectLater(
        repository.approveInvoice(99),
        throwsA(daoError(InvoiceDaoError.invoiceNotFound)),
      );
    });
  });
}
