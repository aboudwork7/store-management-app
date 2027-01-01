import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/favorites/data/dao/favorites_dao.dart';
import 'package:store/features/favorites/data/repositories/favorites_repository.dart';

import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/products/data/repositories/products_repository.dart';

class MockProductsRepository extends Mock
    implements ProductsRepository {}

void main() {
  late AppDatabase database;
  late FavoritesDao dao;
  late MockProductsRepository productsRepository;
  late FavoritesRepository repository;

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
    stock: 10,
  );

  final charger = ProductModel(
    recordKey: 'local:charger',
    title: 'Charger',
    category: 'mobile-accessories',
    price: 25,
    stock: 30,
  );

  final cancelledError = isA<ApiException>().having(
    (error) => error.type,
    'type',
    ApiErrorType.cancelled,
  );

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );

    await database.initialize();

    dao = FavoritesDao(database);

    productsRepository = MockProductsRepository();

    when(
      () => productsRepository.accountId,
    ).thenReturn(accountId);

    repository = FavoritesRepository(
      dao,
      productsRepository,
    );
  });

  tearDown(() async {
    await database.close();
  });

  group('FavoritesRepository - Local storage', () {
    // 1. Empty favorites.

    test('returns empty list when no favorites exist', () async {
      final keys = await repository.getFavoriteKeys();

      expect(keys, isEmpty);

      expect(
        await repository.isFavorite(phone.recordKey),
        isFalse,
      );
    });

    // 2. Add favorite.

    test('adds product to favorites', () async {
      await repository.addFavorite(phone.recordKey);

      expect(
        await repository.isFavorite(phone.recordKey),
        isTrue,
      );

      expect(
        await repository.getFavoriteKeys(),
        [phone.recordKey],
      );
    });

    // 3. Prevent duplicate favorites.

    test('prevents duplicate favorite records', () async {
      await Future.wait([
        repository.addFavorite(phone.recordKey),
        repository.addFavorite(phone.recordKey),
        repository.addFavorite(phone.recordKey),
      ]);

      final keys = await repository.getFavoriteKeys();

      expect(keys, hasLength(1));
      expect(keys.single, phone.recordKey);
    });

    // 4. Remove favorite.

    test('removes a product from favorites', () async {
      await repository.addFavorite(phone.recordKey);

      await repository.removeFavorite(phone.recordKey);

      expect(
        await repository.isFavorite(phone.recordKey),
        isFalse,
      );

      expect(
        await repository.getFavoriteKeys(),
        isEmpty,
      );
    });

    // 5. Toggle favorite status.

    test('toggles favorite status correctly', () async {
      final added = await repository.toggleFavorite(
        phone.recordKey,
      );

      expect(added, isTrue);

      expect(
        await repository.isFavorite(phone.recordKey),
        isTrue,
      );

      final removed = await repository.toggleFavorite(
        phone.recordKey,
      );

      expect(removed, isFalse);

      expect(
        await repository.isFavorite(phone.recordKey),
        isFalse,
      );
    });

    // 6. Concurrent toggle operations.

    test('handles concurrent toggle operations atomically', () async {
      final results = await Future.wait([
        repository.toggleFavorite(phone.recordKey),
        repository.toggleFavorite(phone.recordKey),
      ]);

      expect(
        results,
        unorderedEquals([true, false]),
      );

      expect(
        await repository.isFavorite(phone.recordKey),
        isFalse,
      );

      expect(
        await repository.getFavoriteKeys(),
        isEmpty,
      );
    });

    // 7. Account isolation.

    test('isolates favorites between accounts', () async {
      await repository.addFavorite(phone.recordKey);

      final secondProductsRepository =
          MockProductsRepository();

      when(
        () => secondProductsRepository.accountId,
      ).thenReturn(2);

      final secondRepository = FavoritesRepository(
        dao,
        secondProductsRepository,
      );

      expect(
        await secondRepository.isFavorite(
          phone.recordKey,
        ),
        isFalse,
      );

      await secondRepository.addFavorite(
        laptop.recordKey,
      );

      expect(
        await repository.getFavoriteKeys(),
        [phone.recordKey],
      );

      expect(
        await secondRepository.getFavoriteKeys(),
        [laptop.recordKey],
      );

      await secondRepository.addFavorite(
        phone.recordKey,
      );

      await repository.removeFavorite(
        phone.recordKey,
      );

      expect(
        await secondRepository.isFavorite(
          phone.recordKey,
        ),
        isTrue,
      );
    });

    // 8. Invalid product keys.

    test('rejects invalid favorite product keys', () async {
      for (final key in [
        '',
        'invalid',
        'remote:0',
        'remote:-1',
        'remote:abc',
        'remote:01',
        'local:',
      ]) {
        await expectLater(
          repository.addFavorite(key),
          throwsA(isA<ArgumentError>()),
        );
      }

      expect(
        await repository.getFavoriteKeys(),
        isEmpty,
      );
    });

    // 9. Invalid account.

    test('rejects invalid account ID', () async {
      when(
        () => productsRepository.accountId,
      ).thenReturn(0);

      await expectLater(
        repository.getFavoriteKeys(),
        throwsA(isA<ArgumentError>()),
      );

      await expectLater(
        repository.addFavorite(phone.recordKey),
        throwsA(isA<ArgumentError>()),
      );
    });

    // 10. Database operation failure.

    test('propagates database failures', () async {
      final db = await database.database;

      // Only the temporary test database is affected.

      await db.execute(
        'DROP TABLE favorites',
      );

      await expectLater(
        repository.addFavorite(phone.recordKey),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('FavoritesRepository - Fetch products', () {
    // 11. Empty requested keys.

    test('returns empty result for empty product keys', () async {
      final result =
          await repository.fetchFavoriteProducts(
        productKeys: [],
      );

      expect(result.products, isEmpty);
      expect(result.missingKeys, isEmpty);
      expect(result.failedKeys, isEmpty);
      expect(result.errorType, isNull);
      expect(result.hasPartialError, isFalse);
    });

    // 12. Deduplicate and preserve product order.

    test('loads unique products in requested order', () async {
      when(
        () => productsRepository.getProductByKey(
          phone.recordKey,
        ),
      ).thenAnswer((_) async => phone);

      when(
        () => productsRepository.getProductByKey(
          charger.recordKey,
        ),
      ).thenAnswer((_) async => charger);

      final result =
          await repository.fetchFavoriteProducts(
        productKeys: [
          phone.recordKey,
          charger.recordKey,
          phone.recordKey,
        ],
      );

      expect(
        result.products,
        [phone, charger],
      );

      expect(result.missingKeys, isEmpty);
      expect(result.failedKeys, isEmpty);

      verify(
        () => productsRepository.getProductByKey(
          phone.recordKey,
        ),
      ).called(1);

      verify(
        () => productsRepository.getProductByKey(
          charger.recordKey,
        ),
      ).called(1);
    });

    // 13. Missing favorite products.

    test('reports missing products separately', () async {
      await repository.addFavorite(laptop.recordKey);

      when(
        () => productsRepository.getProductByKey(
          phone.recordKey,
        ),
      ).thenAnswer((_) async => phone);

      when(
        () => productsRepository.getProductByKey(
          laptop.recordKey,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.notFound,
        ),
      );

      final result =
          await repository.fetchFavoriteProducts(
        productKeys: [
          phone.recordKey,
          laptop.recordKey,
        ],
      );

      expect(result.products, [phone]);

      expect(
        result.missingKeys,
        {laptop.recordKey},
      );

      expect(result.failedKeys, isEmpty);
      expect(result.errorType, isNull);
      expect(result.hasPartialError, isFalse);

      // Repository reports missing keys without
      // automatically deleting favorite records.

      expect(
        await repository.isFavorite(laptop.recordKey),
        isTrue,
      );
    });

    // 14. Partial loading failure.

    test('preserves successful products on connection failure', () async {
      when(
        () => productsRepository.getProductByKey(
          phone.recordKey,
        ),
      ).thenAnswer((_) async => phone);

      when(
        () => productsRepository.getProductByKey(
          laptop.recordKey,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.connection,
        ),
      );

      final result =
          await repository.fetchFavoriteProducts(
        productKeys: [
          phone.recordKey,
          laptop.recordKey,
        ],
      );

      expect(result.products, [phone]);

      expect(
        result.failedKeys,
        {laptop.recordKey},
      );

      expect(
        result.errorType,
        ApiErrorType.connection,
      );

      expect(result.hasPartialError, isTrue);
      expect(result.missingKeys, isEmpty);
    });

    // 15. Multiple loading errors.

    test('keeps first error type and all failed keys', () async {
      when(
        () => productsRepository.getProductByKey(
          phone.recordKey,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.timeout,
        ),
      );

      when(
        () => productsRepository.getProductByKey(
          laptop.recordKey,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.server,
        ),
      );

      final result =
          await repository.fetchFavoriteProducts(
        productKeys: [
          phone.recordKey,
          laptop.recordKey,
        ],
      );

      expect(result.products, isEmpty);

      expect(
        result.failedKeys,
        {
          phone.recordKey,
          laptop.recordKey,
        },
      );

      expect(
        result.errorType,
        ApiErrorType.timeout,
      );

      expect(result.hasPartialError, isTrue);
    });

    // 16. Unexpected errors.

    test('maps unexpected errors to unknown error type', () async {
      when(
        () => productsRepository.getProductByKey(
          phone.recordKey,
        ),
      ).thenThrow(
        StateError('Unexpected failure'),
      );

      final result =
          await repository.fetchFavoriteProducts(
        productKeys: [phone.recordKey],
      );

      expect(result.products, isEmpty);

      expect(
        result.failedKeys,
        {phone.recordKey},
      );

      expect(
        result.errorType,
        ApiErrorType.unknown,
      );
    });

    // 17. Limit concurrent product requests.

    test('loads products in batches of at most four', () async {
      final products = List.generate(
        9,
        (index) => ProductModel(
          recordKey: 'remote:${index + 1}',
          remoteId: index + 1,
          title: 'Product ${index + 1}',
          category: 'smartphones',
          price: 100,
          stock: 10,
        ),
      );

      var activeRequests = 0;
      var maximumActiveRequests = 0;

      for (final product in products) {
        when(
          () => productsRepository.getProductByKey(
            product.recordKey,
          ),
        ).thenAnswer((_) async {
          activeRequests++;

          if (activeRequests > maximumActiveRequests) {
            maximumActiveRequests = activeRequests;
          }

          await Future<void>.delayed(
            Duration.zero,
          );

          activeRequests--;

          return product;
        });
      }

      final result =
          await repository.fetchFavoriteProducts(
        productKeys: products.map(
          (product) => product.recordKey,
        ),
      );

      expect(result.products, products);
      expect(result.products, hasLength(9));
      expect(maximumActiveRequests, 4);
      expect(activeRequests, 0);
      expect(result.failedKeys, isEmpty);
    });
  });

  group('FavoritesRepository - Cancellation', () {
    // 18. Cancelled before loading.

    test('rejects request cancelled before loading', () async {
      final cancelToken = CancelToken();

      cancelToken.cancel('Test cancellation');

      await expectLater(
        repository.fetchFavoriteProducts(
          productKeys: [phone.recordKey],
          cancelToken: cancelToken,
        ),
        throwsA(cancelledError),
      );

      verifyNever(
        () => productsRepository.getProductByKey(
          phone.recordKey,
          cancelToken: cancelToken,
        ),
      );
    });

    // 19. Product request cancellation.

    test('propagates cancellation from products repository', () async {
      when(
        () => productsRepository.getProductByKey(
          phone.recordKey,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.cancelled,
        ),
      );

      await expectLater(
        repository.fetchFavoriteProducts(
          productKeys: [phone.recordKey],
        ),
        throwsA(cancelledError),
      );
    });

    // 20. Cancel during loading.

    test('rejects result when cancelled during loading', () async {
      final cancelToken = CancelToken();

      final completer = Completer<ProductModel>();

      when(
        () => productsRepository.getProductByKey(
          phone.recordKey,
          cancelToken: cancelToken,
        ),
      ).thenAnswer(
        (_) => completer.future,
      );

      final request =
          repository.fetchFavoriteProducts(
        productKeys: [phone.recordKey],
        cancelToken: cancelToken,
      );

      final expectation = expectLater(
        request,
        throwsA(cancelledError),
      );

      cancelToken.cancel('Cancelled during loading');

      completer.complete(phone);

      await expectation;
    });
  });
}