import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/products/data/dao/product_override_dao.dart';
import 'package:store/features/products/data/datasources/products_remote_datasource.dart';
import 'package:store/features/products/data/models/category_model.dart';
import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/products/data/repositories/products_repository.dart';

class MockProductsRemoteDataSource extends Mock
    implements ProductsRemoteDataSource {}

void main() {
  late AppDatabase database;
  late ProductOverrideDao dao;
  late MockProductsRemoteDataSource remote;
  late ProductsRepository repository;

  const accountId = 1;

  final phone = ProductModel(
    recordKey: 'remote:1',
    remoteId: 1,
    title: 'Phone',
    category: 'smartphones',
    price: 500,
    stock: 20,
  );

  final laptop = ProductModel(
    recordKey: 'remote:2',
    remoteId: 2,
    title: 'Laptop',
    category: 'laptops',
    price: 1000,
    stock: 5,
  );

  final charger = ProductModel(
    recordKey: 'local:charger',
    title: 'Charger',
    description: 'Fast charging adapter',
    category: 'mobile-accessories',
    price: 25,
    stock: 30,
  );

  ProductsPage page(
    List<ProductModel> products, {
    int skip = 0,
    int limit = 50,
    int? total,
  }) {
    return ProductsPage(
      products: products,
      total: total ?? products.length,
      skip: skip,
      limit: limit,
    );
  }

  void stubMergedPage(
    List<ProductModel> products,
  ) {
    when(
      () => remote.fetchProducts(
        limit: 50,
        skip: 0,
        query: '',
        category: '',
      ),
    ).thenAnswer(
      (_) async => page(products),
    );
  }

  final validationError = isA<ApiException>().having(
    (error) => error.type,
    'type',
    ApiErrorType.validation,
  );

  final notFoundError = isA<ApiException>().having(
    (error) => error.type,
    'type',
    ApiErrorType.notFound,
  );

  setUpAll(() {
    sqfliteFfiInit();

    registerFallbackValue(phone);
  });

  setUp(() async {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );

    await database.initialize();

    dao = ProductOverrideDao(database);

    remote = MockProductsRemoteDataSource();

    repository = ProductsRepository(
      remote,
      dao,
      accountId: accountId,
    );
  });

  tearDown(() async {
    await database.close();
  });

  group('ProductsRepository - Fetch products', () {
    // 1. Direct API pagination.

    test('fetches remote products with pagination', () async {
      when(
        () => remote.fetchProducts(
          limit: 10,
          skip: 10,
          query: 'phone',
          category: '',
          sort: ProductSort.priceAsc,
        ),
      ).thenAnswer(
        (_) async => page(
          [phone],
          skip: 10,
          limit: 10,
          total: 30,
        ),
      );

      final result = await repository.fetchProducts(
        limit: 10,
        skip: 10,
        query: ' phone ',
        sort: ProductSort.priceAsc,
      );

      expect(result.products, [phone]);
      expect(result.total, 30);
      expect(result.nextSkip, 11);
      expect(result.hasMore, isTrue);
    });

    // 2. Merge local and remote products.

    test('merges local products and remote overrides', () async {
      final updatedPhone = phone.copyWith(
        title: 'Updated Phone',
        price: 450,
      );

      await dao.saveProduct(
        accountId: accountId,
        product: updatedPhone,
      );

      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      await dao.markDeleted(
        accountId: accountId,
        recordKey: laptop.recordKey,
        remoteId: laptop.remoteId,
      );

      stubMergedPage([phone, laptop]);

      final result = await repository.fetchProducts(
        limit: 0,
      );

      expect(
        result.products,
        [updatedPhone, charger],
      );

      expect(result.total, 2);
      expect(result.hasMore, isFalse);
    });

    // 3. Search and category combination.

    test('combines search and category filters', () async {
      when(
        () => remote.fetchProducts(
          limit: 50,
          skip: 0,
          query: 'phone',
          category: null,
        ),
      ).thenAnswer(
        (_) async => page([phone, laptop]),
      );

      final result = await repository.fetchProducts(
        query: 'phone',
        category: 'smartphones',
      );

      expect(result.products, [phone]);
      expect(result.total, 1);
    });

    // 4. Load multiple remote pages.

    test('collects multiple remote pages before merging', () async {
      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      when(
        () => remote.fetchProducts(
          limit: 50,
          skip: 0,
          query: '',
          category: '',
        ),
      ).thenAnswer(
        (_) async => page(
          [phone],
          total: 2,
        ),
      );

      when(
        () => remote.fetchProducts(
          limit: 50,
          skip: 1,
          query: '',
          category: '',
        ),
      ).thenAnswer(
        (_) async => page(
          [laptop],
          skip: 1,
          total: 2,
        ),
      );

      final result = await repository.fetchProducts(
        limit: 0,
      );

      expect(
        result.products,
        [phone, laptop, charger],
      );

      expect(result.total, 3);
    });

    // 5-8. Sorting merged products.

    final sortingCases = {
      ProductSort.titleAsc: [
        charger,
        laptop,
        phone,
      ],
      ProductSort.titleDesc: [
        phone,
        laptop,
        charger,
      ],
      ProductSort.priceAsc: [
        charger,
        phone,
        laptop,
      ],
      ProductSort.priceDesc: [
        laptop,
        phone,
        charger,
      ],
    };

    for (final entry in sortingCases.entries) {
      test('sorts products using ${entry.key.name}', () async {
        await dao.saveProduct(
          accountId: accountId,
          product: charger,
        );

        stubMergedPage([phone, laptop]);

        final result = await repository.fetchProducts(
          limit: 0,
          sort: entry.key,
        );

        expect(result.products, entry.value);
      });
    }

    // 9. Search local products.

    test('searches local products by description', () async {
      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      when(
        () => remote.fetchProducts(
          limit: 50,
          skip: 0,
          query: 'FAST',
          category: null,
        ),
      ).thenAnswer(
        (_) async => page([]),
      );

      final result = await repository.fetchProducts(
        query: ' FAST ',
        category: 'mobile-accessories',
      );

      expect(result.products, [charger]);
      expect(result.total, 1);
    });

    // 10. Cached pagination.

    test('reuses snapshot for subsequent pages', () async {
      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      stubMergedPage([phone, laptop]);

      final firstPage = await repository.fetchProducts(
        limit: 1,
      );

      final secondPage = await repository.fetchProducts(
        limit: 1,
        skip: 1,
      );

      expect(firstPage.products, [phone]);
      expect(secondPage.products, [laptop]);

      expect(firstPage.total, 3);
      expect(secondPage.total, 3);

      verify(
        () => remote.fetchProducts(
          limit: 50,
          skip: 0,
          query: '',
          category: '',
        ),
      ).called(1);
    });

    // 11. Invalidate cached products after update.

    test('invalidates snapshot after product update', () async {
      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      stubMergedPage([phone]);

      await repository.fetchProducts(limit: 1);

      final updatedCharger = charger.copyWith(
        price: 30,
      );

      await repository.updateProduct(updatedCharger);

      final result = await repository.fetchProducts(
        skip: 1,
        limit: 1,
      );

      expect(result.products, [updatedCharger]);

      verify(
        () => remote.fetchProducts(
          limit: 50,
          skip: 0,
          query: '',
          category: '',
        ),
      ).called(2);
    });

    // 12. Account isolation.

    test('does not expose another account local products', () async {
      await dao.saveProduct(
        accountId: 2,
        product: charger,
      );

      when(
        () => remote.fetchProducts(
          limit: 20,
          skip: 0,
          query: '',
          category: '',
        ),
      ).thenAnswer(
        (_) async => page([phone]),
      );

      final result = await repository.fetchProducts();

      expect(result.products, [phone]);

      await expectLater(
        repository.getProductByKey(charger.recordKey),
        throwsA(notFoundError),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );

      expect(
        await dao.getAll(accountId: 2),
        hasLength(1),
      );
    });
  });

  group('ProductsRepository - Product details', () {
    // 13. Retrieve local product.

    test('returns locally saved product', () async {
      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      final result = await repository.getProductByKey(
        charger.recordKey,
      );

      expect(result, charger);

      verifyZeroInteractions(remote);
    });

    // 14. Deleted remote product.

    test('rejects a deleted product without calling API', () async {
      await dao.markDeleted(
        accountId: accountId,
        recordKey: phone.recordKey,
        remoteId: phone.remoteId,
      );

      await expectLater(
        repository.getProductByKey(phone.recordKey),
        throwsA(notFoundError),
      );

      verifyZeroInteractions(remote);
    });

    // 15. Retrieve remote product.

    test('fetches remote product when no override exists', () async {
      when(
        () => remote.fetchProductById(1),
      ).thenAnswer((_) async => phone);

      final result = await repository.getProductByKey(
        'remote:1',
      );

      expect(result, phone);

      verify(
        () => remote.fetchProductById(1),
      ).called(1);
    });

    // 16. Invalid product key.

    test('rejects invalid product keys', () async {
      for (final key in [
        '',
        'invalid',
        'remote:0',
        'remote:abc',
        'local:missing',
      ]) {
        await expectLater(
          repository.getProductByKey(key),
          throwsA(notFoundError),
        );
      }

      verifyZeroInteractions(remote);
    });
  });

  group('ProductsRepository - Product mutations', () {
    // 17. Add product.

    test('adds product and stores local copy', () async {
      when(
        () => remote.addProduct(any()),
      ).thenAnswer((_) async {});

      final result = await repository.addProduct(
        title: '  Keyboard  ',
        description: '  Wireless keyboard  ',
        category: '  laptops  ',
        price: 45,
        stock: 15,
      );

      expect(result.title, 'Keyboard');

      expect(
        result.description,
        'Wireless keyboard',
      );

      expect(result.category, 'laptops');
      expect(result.isLocal, isTrue);
      expect(result.remoteId, isNull);

      expect(
        result.recordKey,
        startsWith('local:'),
      );

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: result.recordKey,
      );

      expect(stored?.product, result);

      verify(
        () => remote.addProduct(result),
      ).called(1);
    });

    // 18. Add product failure.

    test('does not save product when remote add fails', () async {
      when(
        () => remote.addProduct(any()),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.connection,
        ),
      );

      await expectLater(
        repository.addProduct(
          title: 'Keyboard',
          description: '',
          category: 'laptops',
          price: 45,
          stock: 15,
        ),
        throwsA(isA<ApiException>()),
      );

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );
    });

    // 19. Update local product.

    test('updates local product without remote request', () async {
      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      final updated = charger.copyWith(
        title: 'New Charger',
        stock: 50,
      );

      final result = await repository.updateProduct(
        updated,
      );

      expect(result, updated);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: charger.recordKey,
      );

      expect(stored?.product, updated);

      verifyZeroInteractions(remote);
    });

    // 20. Update remote product.

    test('updates remote product and stores override', () async {
      final updated = phone.copyWith(
        price: 400,
      );

      when(
        () => remote.updateProduct(updated),
      ).thenAnswer((_) async {});

      final result = await repository.updateProduct(
        updated,
      );

      expect(result, updated);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: phone.recordKey,
      );

      expect(stored?.product, updated);
      expect(stored?.remoteId, 1);

      verify(
        () => remote.updateProduct(updated),
      ).called(1);
    });

    // 21. Delete local product.

    test('deletes local product without remote request', () async {
      await dao.saveProduct(
        accountId: accountId,
        product: charger,
      );

      await repository.deleteProduct(charger);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: charger.recordKey,
      );

      expect(stored?.isDeleted, isTrue);

      await expectLater(
        repository.getProductByKey(charger.recordKey),
        throwsA(notFoundError),
      );

      verifyZeroInteractions(remote);
    });

    // 22. Delete remote product.

    test('deletes remote product and stores deletion marker', () async {
      when(
        () => remote.deleteProduct(1),
      ).thenAnswer((_) async {});

      await repository.deleteProduct(phone);

      final stored = await dao.getOverride(
        accountId: accountId,
        recordKey: phone.recordKey,
      );

      expect(stored?.isDeleted, isTrue);
      expect(stored?.remoteId, 1);

      verify(
        () => remote.deleteProduct(1),
      ).called(1);
    });
  });

  group('ProductsRepository - Validation and errors', () {
    // 23. Invalid product data.

    test('rejects invalid product data', () async {
      final invalidProducts = [
        phone.copyWith(title: ''),
        phone.copyWith(category: ''),
        phone.copyWith(price: -10),
        phone.copyWith(price: double.nan),
        phone.copyWith(price: double.infinity),
        phone.copyWith(stock: -1),
      ];

      for (final product in invalidProducts) {
        await expectLater(
          repository.updateProduct(product),
          throwsA(validationError),
        );
      }

      expect(
        await dao.getAll(accountId: accountId),
        isEmpty,
      );

      verifyZeroInteractions(remote);
    });

    // 24. Invalid pagination.

    test('rejects negative pagination values', () async {
      await expectLater(
        repository.fetchProducts(limit: -1),
        throwsA(isA<ArgumentError>()),
      );

      await expectLater(
        repository.fetchProducts(skip: -1),
        throwsA(isA<ArgumentError>()),
      );

      verifyZeroInteractions(remote);
    });

    // 25. Request cancellation.

    test('rejects a cancelled request', () async {
      final cancelToken = CancelToken();

      cancelToken.cancel('Test cancellation');

      await expectLater(
        repository.fetchProducts(
          cancelToken: cancelToken,
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.cancelled,
          ),
        ),
      );

      verifyZeroInteractions(remote);
    });

    // 26. Connection failure.

    test('propagates API connection errors', () async {
      when(
        () => remote.fetchProducts(
          limit: 20,
          skip: 0,
          query: '',
          category: '',
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.connection,
        ),
      );

      await expectLater(
        repository.fetchProducts(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.connection,
          ),
        ),
      );
    });

    // 27. Fetch categories.

    test('fetches product categories', () async {
      const categories = [
        CategoryModel(
          slug: 'smartphones',
          name: 'Smartphones',
          url: 'https://example.com/smartphones',
        ),
      ];

      when(
        () => remote.fetchCategories(),
      ).thenAnswer((_) async => categories);

      final result = await repository.fetchCategories();

      expect(result, categories);

      verify(
        () => remote.fetchCategories(),
      ).called(1);
    });
  });
}