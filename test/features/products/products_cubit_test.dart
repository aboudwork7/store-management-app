import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/features/products/data/datasources/products_remote_datasource.dart';
import 'package:store/features/products/data/models/category_model.dart';
import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/products/data/repositories/products_repository.dart';
import 'package:store/features/products/presentation/cubit/products_cubit.dart';
import 'package:store/features/products/presentation/cubit/products_state.dart';

class MockProductsRepository extends Mock implements ProductsRepository {}

void main() {
  final first = ProductModel(
    recordKey: 'remote:1',
    remoteId: 1,
    title: 'Keyboard',
    category: 'electronics',
    price: 25,
    stock: 10,
  );

  final second = ProductModel(
    recordKey: 'remote:2',
    remoteId: 2,
    title: 'Mouse',
    category: 'electronics',
    price: 15,
    stock: 7,
  );

  final third = ProductModel(
    recordKey: 'remote:3',
    remoteId: 3,
    title: 'Notebook',
    category: 'stationery',
    price: 5,
    stock: 20,
  );

  final updatedFirst = first.copyWith(price: 30);

  const electronics = CategoryModel(
    slug: 'electronics',
    name: 'Electronics',
    url: 'https://example.com/electronics',
  );

  const stationery = CategoryModel(
    slug: 'stationery',
    name: 'Stationery',
    url: 'https://example.com/stationery',
  );

  const categories = [electronics, stationery];

  ProductsPage page(
    List<ProductModel> items, {
    int skip = 0,
    int total = 4,
  }) {
    return ProductsPage(
      products: items,
      total: total,
      skip: skip,
      limit: 20,
    );
  }

  final firstPage = page([first, second]);
  final nextPage = page([updatedFirst, third], skip: 2);

  late MockProductsRepository repository;
  late ProductsCubit cubit;

  setUpAll(() {
    registerFallbackValue(CancelToken());
    registerFallbackValue(ProductSort.none);
  });

  void stubProducts(Future<ProductsPage> Function(Invocation) operation) {
    when(
      () => repository.fetchProducts(
        limit: 20,
        skip: any(named: 'skip'),
        query: any(named: 'query'),
        category: any(named: 'category'),
        sort: any(named: 'sort'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(operation);
  }

  void stubCategories(
    Future<List<CategoryModel>> Function(Invocation) operation,
  ) {
    when(
      () => repository.fetchCategories(
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer(operation);
  }

  void verifyProducts({
    int skip = 0,
    String query = '',
    String category = '',
    ProductSort sort = ProductSort.none,
    int count = 1,
  }) {
    verify(
      () => repository.fetchProducts(
        limit: 20,
        skip: skip,
        query: query,
        category: category,
        sort: sort,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).called(count);
  }

  void verifyNoProducts() {
    verifyNever(
      () => repository.fetchProducts(
        limit: 20,
        skip: any(named: 'skip'),
        query: any(named: 'query'),
        category: any(named: 'category'),
        sort: any(named: 'sort'),
        cancelToken: any(named: 'cancelToken'),
      ),
    );
  }

  setUp(() {
    repository = MockProductsRepository();

    stubProducts((_) async => firstPage);
    stubCategories((_) async => categories);

    cubit = ProductsCubit(repository);
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  group('ProductsCubit - Initialization and loading', () {
    test('initializes products and categories successfully', () async {
      expect(cubit.state, ProductsState());

      await cubit.initialize();

      expect(cubit.state.status, ProductsStatus.success);
      expect(cubit.state.categoriesStatus, ProductsStatus.success);
      expect(cubit.state.products, [first, second]);
      expect(cubit.state.categories, categories);
      expect(cubit.state.total, 4);
      expect(cubit.state.nextSkip, 2);
      expect(cubit.state.hasMore, isTrue);

      verifyProducts();

      verify(
        () => repository.fetchCategories(
          cancelToken: any(named: 'cancelToken'),
        ),
      ).called(1);
    });

    test('loads products and categories concurrently', () async {
      final productsPending = Completer<ProductsPage>();
      final categoriesPending = Completer<List<CategoryModel>>();

      stubProducts((_) => productsPending.future);
      stubCategories((_) => categoriesPending.future);

      final request = cubit.initialize();

      expect(cubit.state.status, ProductsStatus.loading);
      expect(cubit.state.categoriesStatus, ProductsStatus.loading);

      final productsReady = cubit.stream.firstWhere(
        (state) => state.status == ProductsStatus.success,
      );

      productsPending.complete(firstPage);
      await productsReady.timeout(const Duration(seconds: 5));

      expect(cubit.state.categoriesStatus, ProductsStatus.loading);

      categoriesPending.complete(categories);
      await request;

      expect(cubit.state.categoriesStatus, ProductsStatus.success);
      expect(cubit.state.categories, categories);
    });

    test('category failure does not prevent products from loading', () async {
      stubCategories((_) async {
        throw const ApiException(type: ApiErrorType.connection);
      });

      await cubit.initialize();

      expect(cubit.state.status, ProductsStatus.success);
      expect(cubit.state.products, [first, second]);
      expect(cubit.state.categoriesStatus, ProductsStatus.failure);
      expect(cubit.state.categoriesErrorType, ApiErrorType.connection);
      expect(cubit.state.errorType, isNull);
    });

    test('product failure does not prevent categories from loading', () async {
      stubProducts((_) async {
        throw const ApiException(type: ApiErrorType.server);
      });

      await cubit.initialize();

      expect(cubit.state.status, ProductsStatus.failure);
      expect(cubit.state.errorType, ApiErrorType.server);
      expect(cubit.state.categoriesStatus, ProductsStatus.success);
      expect(cubit.state.categories, categories);

      stubProducts((_) async => firstPage);
      await cubit.loadProducts();

      expect(cubit.state.status, ProductsStatus.success);
      expect(cubit.state.errorType, isNull);
    });

    test('emits loading and success for empty products page', () async {
      stubProducts((_) async => page([], total: 0));

      final emissions = expectLater(
        cubit.stream.map((state) => state.status),
        emitsInOrder([ProductsStatus.loading, ProductsStatus.success]),
      );

      await cubit.loadProducts();
      await emissions;

      expect(cubit.state.products, isEmpty);
      expect(cubit.state.total, 0);
      expect(cubit.state.nextSkip, 0);
      expect(cubit.state.hasMore, isFalse);
    });

    test('retains existing products during refresh and replaces on success',
        () async {
      await cubit.loadProducts();

      final pending = Completer<ProductsPage>();
      stubProducts((_) => pending.future);

      final request = cubit.refresh();

      expect(cubit.state.status, ProductsStatus.success);
      expect(cubit.state.isRefreshing, isTrue);
      expect(cubit.state.products, [first, second]);

      pending.complete(page([third], total: 1));
      await request;

      expect(cubit.state.products, [third]);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isRefreshing, isFalse);
    });

    test('preserves existing products on failed refresh and retries',
        () async {
      await cubit.loadProducts();

      stubProducts((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.refresh();

      expect(cubit.state.status, ProductsStatus.success);
      expect(cubit.state.products, [first, second]);
      expect(cubit.state.errorType, ApiErrorType.timeout);
      expect(cubit.state.isRefreshing, isFalse);

      stubProducts((_) async => page([third], total: 1));
      await cubit.refresh();

      expect(cubit.state.products, [third]);
      expect(cubit.state.errorType, isNull);
    });

    test('maps unexpected product error to unknown', () async {
      stubProducts((_) async {
        throw StateError('Unexpected error');
      });

      await cubit.loadProducts();

      expect(cubit.state.status, ProductsStatus.failure);
      expect(cubit.state.errorType, ApiErrorType.unknown);
    });

    test('ignores older product response after newer load', () async {
      final pending = Completer<ProductsPage>();
      late CancelToken oldToken;

      stubProducts((invocation) {
        oldToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final oldRequest = cubit.loadProducts();

      stubProducts((_) async => page([third], total: 1));
      await cubit.loadProducts();

      expect(oldToken.isCancelled, isTrue);

      pending.complete(firstPage);
      await oldRequest;

      expect(cubit.state.products, [third]);
      expect(cubit.state.status, ProductsStatus.success);
    });
  });

  group('ProductsCubit - Categories', () {
    test('loads categories independently and retries category failure',
        () async {
      stubCategories((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.loadCategories();

      expect(cubit.state.categoriesStatus, ProductsStatus.failure);
      expect(cubit.state.categoriesErrorType, ApiErrorType.timeout);
      expect(cubit.state.status, ProductsStatus.initial);

      stubCategories((_) async => categories);
      await cubit.loadCategories();

      expect(cubit.state.categoriesStatus, ProductsStatus.success);
      expect(cubit.state.categories, categories);
      expect(cubit.state.categoriesErrorType, isNull);
      verifyNoProducts();
    });

    test('ignores outdated category response', () async {
      final pending = Completer<List<CategoryModel>>();
      late CancelToken oldToken;

      stubCategories((invocation) {
        oldToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final oldRequest = cubit.loadCategories();

      stubCategories((_) async => [stationery]);
      await cubit.loadCategories();

      expect(oldToken.isCancelled, isTrue);

      pending.complete(categories);
      await oldRequest;

      expect(cubit.state.categories, [stationery]);
      expect(cubit.state.categoriesStatus, ProductsStatus.success);
    });

    test('ignores outdated category failure', () async {
      final pending = Completer<List<CategoryModel>>();
      stubCategories((_) => pending.future);

      final oldRequest = cubit.loadCategories();

      stubCategories((_) async => [electronics]);
      await cubit.loadCategories();

      pending.completeError(
        const ApiException(type: ApiErrorType.connection),
      );
      await oldRequest;

      expect(cubit.state.categories, [electronics]);
      expect(cubit.state.categoriesStatus, ProductsStatus.success);
      expect(cubit.state.categoriesErrorType, isNull);
    });
  });

  group('ProductsCubit - Search and filters', () {
    test('trims search and debounces rapid changes', () async {
      final completed = cubit.stream.firstWhere(
        (state) =>
            state.status == ProductsStatus.success &&
            state.query == 'Keyboard',
      );

      cubit.onSearchChanged('K');
      cubit.onSearchChanged('Key');
      cubit.onSearchChanged('  Keyboard  ');
      cubit.onSearchChanged('Keyboard');

      expect(cubit.state.query, 'Keyboard');
      expect(cubit.state.status, ProductsStatus.loading);
      expect(cubit.state.products, isEmpty);

      verifyNoProducts();

      await completed.timeout(const Duration(seconds: 5));

      verifyProducts(query: 'Keyboard');
      verifyNoMoreInteractions(repository);
    });

    test('combines search, category and sort then clears all filters',
        () async {
      cubit.onSearchChanged('Keyboard');

      await cubit.setCategory(' electronics ');
      verifyProducts(query: 'Keyboard', category: 'electronics');

      await cubit.setSort(ProductSort.priceAsc);

      expect(cubit.state.category, 'electronics');
      expect(cubit.state.sort, ProductSort.priceAsc);

      verifyProducts(
        query: 'Keyboard',
        category: 'electronics',
        sort: ProductSort.priceAsc,
      );

      await cubit.clearFilters();

      expect(cubit.state.query, '');
      expect(cubit.state.category, '');
      expect(cubit.state.sort, ProductSort.none);

      verifyProducts();
      verifyNoMoreInteractions(repository);
    });

    test('ignores unchanged search, category and sort values', () async {
      await cubit.loadProducts();
      verifyProducts();

      final previous = cubit.state;

      cubit.onSearchChanged('   ');
      await cubit.setCategory(null);
      await cubit.setSort(ProductSort.none);

      expect(cubit.state, same(previous));
      verifyNoMoreInteractions(repository);
    });

    test('search invalidates pending product request before debounce fires',
        () async {
      final pending = Completer<ProductsPage>();
      late CancelToken token;

      stubProducts((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.loadProducts();
      cubit.onSearchChanged('Notebook');

      expect(token.isCancelled, isTrue);

      pending.complete(firstPage);
      await request;

      expect(cubit.state.query, 'Notebook');
      expect(cubit.state.status, ProductsStatus.loading);
      expect(cubit.state.products, isEmpty);

      stubProducts((_) async => page([third], total: 1));
      await cubit.loadProducts();

      expect(cubit.state.products, [third]);
      verifyProducts(query: 'Notebook');
    });
  });

  group('ProductsCubit - Pagination', () {
    test('merges next page without duplicate product record keys', () async {
      await cubit.loadProducts();

      stubProducts((_) async => nextPage);
      await cubit.loadMore();

      expect(cubit.state.products, [updatedFirst, second, third]);
      expect(cubit.state.nextSkip, 4);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isLoadingMore, isFalse);

      verifyProducts();
      verifyProducts(skip: 2);
    });

    test('retains products and offset when load more fails then retries',
        () async {
      await cubit.loadProducts();

      stubProducts((_) async {
        throw const ApiException(type: ApiErrorType.timeout);
      });

      await cubit.loadMore();

      expect(cubit.state.status, ProductsStatus.success);
      expect(cubit.state.products, [first, second]);
      expect(cubit.state.nextSkip, 2);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.loadMoreErrorType, ApiErrorType.timeout);
      expect(cubit.state.isLoadingMore, isFalse);

      stubProducts((_) async => nextPage);
      await cubit.loadMore();

      expect(cubit.state.loadMoreErrorType, isNull);
      expect(cubit.state.products, [updatedFirst, second, third]);
    });

    test('blocks pagination before load, during request and at last page',
        () async {
      await cubit.loadMore();
      verifyNoProducts();

      await cubit.loadProducts();
      verifyProducts();

      final pending = Completer<ProductsPage>();
      stubProducts((_) => pending.future);

      final request = cubit.loadMore();

      expect(cubit.state.isLoadingMore, isTrue);

      await cubit.loadMore();

      pending.complete(nextPage);
      await request;

      await cubit.loadMore();

      verifyProducts(skip: 2);
      verifyNoMoreInteractions(repository);
    });

    test('stops pagination if offset does not advance', () async {
      await cubit.loadProducts();

      stubProducts((_) async => firstPage);
      await cubit.loadMore();

      expect(cubit.state.products, [first, second]);
      expect(cubit.state.hasMore, isFalse);
    });

    test('passes active category and sort to next page request', () async {
      await cubit.setCategory('electronics');
      await cubit.setSort(ProductSort.priceDesc);

      stubProducts((_) async => nextPage);
      await cubit.loadMore();

      verifyProducts(
        skip: 2,
        category: 'electronics',
        sort: ProductSort.priceDesc,
      );

      expect(cubit.state.category, 'electronics');
      expect(cubit.state.sort, ProductSort.priceDesc);
    });

    test('changing category cancels pending pagination response', () async {
      await cubit.loadProducts();

      final pending = Completer<ProductsPage>();
      late CancelToken token;

      stubProducts((invocation) {
        token = invocation.namedArguments[#cancelToken] as CancelToken;
        return pending.future;
      });

      final request = cubit.loadMore();

      stubProducts((_) async => page([third], total: 1));
      await cubit.setCategory('stationery');

      expect(token.isCancelled, isTrue);

      pending.complete(nextPage);
      await request;

      expect(cubit.state.products, [third]);
      expect(cubit.state.category, 'stationery');
      expect(cubit.state.isLoadingMore, isFalse);
    });
  });

  group('ProductsCubit - Disposal', () {
    test('closing cancels active products and category requests', () async {
      final productsPending = Completer<ProductsPage>();
      final categoriesPending = Completer<List<CategoryModel>>();

      late CancelToken productsToken;
      late CancelToken categoriesToken;

      stubProducts((invocation) {
        productsToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return productsPending.future;
      });

      stubCategories((invocation) {
        categoriesToken = invocation.namedArguments[#cancelToken] as CancelToken;
        return categoriesPending.future;
      });

      final request = cubit.initialize();

      await cubit.close();

      expect(productsToken.isCancelled, isTrue);
      expect(categoriesToken.isCancelled, isTrue);

      productsPending.complete(firstPage);
      categoriesPending.completeError(
        const ApiException(type: ApiErrorType.cancelled),
      );

      await request;
      expect(cubit.isClosed, isTrue);
      expect(cubit.state.status, ProductsStatus.loading);
      expect(cubit.state.categoriesStatus, ProductsStatus.loading);
    });

    test('closing cancels pending search debounce', () async {
      cubit.onSearchChanged('Keyboard');

      await cubit.close();
      await Future<void>.delayed(const Duration(milliseconds: 450));

      verifyNoProducts();
      expect(cubit.isClosed, isTrue);
    });
  });

  group('ProductsState - State helpers', () {
    test('protects product and category collections from mutation', () {
      final productList = [first];
      final categoryList = [electronics];

      final state = ProductsState(
        products: productList,
        categories: categoryList,
      );

      productList.clear();
      categoryList.clear();

      expect(state.products, [first]);
      expect(state.categories, [electronics]);

      expect(() => state.products.clear(), throwsUnsupportedError);
      expect(() => state.categories.clear(), throwsUnsupportedError);
    });
  });
}
