import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:mocktail/mocktail.dart';

import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/products/presentation/widgets/product_card.dart';

import 'package:store/features/favorites/data/repositories/favorites_repository.dart';
import 'package:store/features/favorites/presentation/cubit/favorites_cubit.dart';
import 'package:store/features/favorites/presentation/widgets/favorite_button.dart';

class MockFavoritesRepository extends Mock
    implements FavoritesRepository {}

void main() {
  late MockFavoritesRepository repository;
  late FavoritesCubit cubit;

  const categoryName = 'Electronics';

  // Create test product.

  ProductModel createProduct({
    double price = 49.99,
    double rating = 4.6,
    int stock = 25,
    String thumbnail = '',
    List<String> images = const [],
  }) {
    return ProductModel(
      recordKey: 'remote:1',
      remoteId: 1,
      title: 'Test Product',
      description: 'Test Description',
      category: 'electronics',
      price: price,
      rating: rating,
      stock: stock,
      thumbnail: thumbnail,
      images: images,
    );
  }

  setUp(() {
    repository = MockFavoritesRepository();

    when(
      () => repository.getFavoriteKeys(),
    ).thenAnswer(
      (_) async => <String>[],
    );

    cubit = FavoritesCubit(repository);
  });

  tearDown(() async {
    await cubit.close();
  });

  // Build product card.

  Future<void> pumpCard(
    WidgetTester tester, {
    required ProductModel product,
    Locale locale = const Locale('en'),
    VoidCallback? onTap,
  }) async {
    await cubit.initialize();

    await tester.pumpWidget(
      BlocProvider<FavoritesCubit>.value(
        value: cubit,

        child: MaterialApp(
          debugShowCheckedModeBanner: false,

          locale: locale,

          localizationsDelegates:
              AppLocalizations.localizationsDelegates,

          supportedLocales:
              AppLocalizations.supportedLocales,

          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 380,

                child: ProductCard(
                  product: product,
                  categoryName: categoryName,
                  onTap: onTap ?? () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
  }

  // Get current localization.

  AppLocalizations localizations(
    WidgetTester tester,
  ) {
    return AppLocalizations.of(
      tester.element(find.byType(ProductCard)),
    );
  }

  // Extract the original network image provider.

  NetworkImage networkImage(
    WidgetTester tester,
  ) {
    final image = tester.widget<Image>(
      find.byType(Image),
    );

    final provider = image.image;

    if (provider is ResizeImage) {
      return provider.imageProvider as NetworkImage;
    }

    return provider as NetworkImage;
  }

  group('ProductCard - Product information', () {
    // 1. Display title and category.

    testWidgets(
      'displays product title and category',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(),
        );

        expect(
          find.text('Test Product'),
          findsOneWidget,
        );

        expect(
          find.text(categoryName),
          findsOneWidget,
        );

        expect(
          find.byType(FavoriteButton),
          findsOneWidget,
        );
      },
    );

    // 2. English price formatting.

    testWidgets(
      'formats product price in English',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(price: 1234.50),
        );

        final expectedPrice =
            NumberFormat.simpleCurrency(
          locale: 'en',
          name: 'USD',
        ).format(1234.50);

        expect(
          find.text(expectedPrice),
          findsOneWidget,
        );
      },
    );

    // 3. Arabic price formatting and RTL.

    testWidgets(
      'formats product price in Arabic with RTL',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(price: 1234.50),
          locale: const Locale('ar'),
        );

        final expectedPrice =
            NumberFormat.simpleCurrency(
          locale: 'ar',
          name: 'USD',
        ).format(1234.50);

        expect(
          find.text(expectedPrice),
          findsOneWidget,
        );

        expect(
          Directionality.of(
            tester.element(find.byType(ProductCard)),
          ),
          TextDirection.rtl,
        );
      },
    );

    // 4. Display positive rating.

    testWidgets(
      'displays product rating and star icon',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(rating: 4.6),
        );

        final l10n = localizations(tester);

        expect(
          find.text('4.6'),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.star_rounded),
          findsOneWidget,
        );

        expect(
          find.byTooltip(l10n.productRating),
          findsOneWidget,
        );
      },
    );

    // 5. Hide unavailable rating.

    testWidgets(
      'hides rating when rating is zero',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(rating: 0),
        );

        expect(
          find.byIcon(Icons.star_rounded),
          findsNothing,
        );

        expect(
          find.text('0.0'),
          findsNothing,
        );
      },
    );
  });

  group('ProductCard - Stock status', () {
    // 6. Available stock.

    testWidgets(
      'displays available stock quantity',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(stock: 25),
        );

        final l10n = localizations(tester);

        expect(
          find.text('${l10n.productStock}: 25'),
          findsOneWidget,
        );

        expect(
          find.text(l10n.outOfStock),
          findsNothing,
        );
      },
    );

    // 7. Low stock threshold.

    testWidgets(
      'displays low stock badge at threshold',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(stock: 10),
        );

        final l10n = localizations(tester);

        expect(
          find.text('${l10n.productLowStock}: 10'),
          findsOneWidget,
        );
      },
    );

    // 8. Stock above low stock threshold.

    testWidgets(
      'displays normal badge above low stock threshold',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(stock: 11),
        );

        final l10n = localizations(tester);

        expect(
          find.text('${l10n.productStock}: 11'),
          findsOneWidget,
        );

        expect(
          find.text('${l10n.productLowStock}: 11'),
          findsNothing,
        );
      },
    );

    // 9. Out of stock.

    testWidgets(
      'displays out of stock badge',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(stock: 0),
        );

        final l10n = localizations(tester);

        expect(
          find.text(l10n.outOfStock),
          findsOneWidget,
        );

        expect(
          find.text('${l10n.productStock}: 0'),
          findsNothing,
        );
      },
    );
  });

  group('ProductCard - Images', () {
    // 10. No product image.

    testWidgets(
      'displays placeholder when images are unavailable',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(),
        );

        expect(
          find.byIcon(Icons.inventory_2_outlined),
          findsOneWidget,
        );

        expect(
          find.byType(Image),
          findsNothing,
        );
      },
    );

    // 11. Prefer thumbnail.

    testWidgets(
      'uses thumbnail before product images',
      (tester) async {
        const thumbnail =
            'https://example.invalid/thumbnail.png';

        await pumpCard(
          tester,
          product: createProduct(
            thumbnail: thumbnail,

            images: const [
              'https://example.invalid/image.png',
            ],
          ),
        );

        expect(
          networkImage(tester).url,
          thumbnail,
        );
      },
    );

    // 12. Fall back to first product image.

    testWidgets(
      'uses first product image when thumbnail is empty',
      (tester) async {
        const firstImage =
            'https://example.invalid/first.png';

        await pumpCard(
          tester,
          product: createProduct(
            images: const [
              firstImage,
              'https://example.invalid/second.png',
            ],
          ),
        );

        expect(
          networkImage(tester).url,
          firstImage,
        );
      },
    );

    // 13. Handle image loading failure.

    testWidgets(
      'provides placeholder for image loading errors',
      (tester) async {
        await pumpCard(
          tester,
          product: createProduct(
            thumbnail:
                'https://example.invalid/broken.png',
          ),
        );

        final finder = find.byType(Image);

        final image = tester.widget<Image>(finder);

        expect(
          image.errorBuilder,
          isNotNull,
        );

        final fallback = image.errorBuilder!(
          tester.element(finder),
          StateError('Image loading failed'),
          null,
        );

        expect(fallback, isA<Center>());

        final placeholder = fallback as Center;

        expect(
          placeholder.child,
          isA<Icon>().having(
            (icon) => icon.icon,
            'icon',
            Icons.inventory_2_outlined,
          ),
        );
      },
    );
  });

  group('ProductCard - User interactions', () {
    // 14. Open product details.

    testWidgets(
      'invokes callback when product card is tapped',
      (tester) async {
        int tapCount = 0;

        await pumpCard(
          tester,
          product: createProduct(),
          onTap: () {
            tapCount++;
          },
        );

        await tester.tap(
          find.text('Test Product'),
        );

        await tester.pump();

        expect(tapCount, 1);
      },
    );

    // 15. Add product to favorites.

    testWidgets(
      'adds product to favorites without opening details',
      (tester) async {
        final product = createProduct();

        int tapCount = 0;

        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenAnswer((_) async => true);

        await pumpCard(
          tester,
          product: product,
          onTap: () {
            tapCount++;
          },
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsOneWidget,
        );

        await tester.tap(
          find.widgetWithIcon(
            IconButton,
            Icons.favorite_border_rounded,
          ),
        );

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state.isFavorite(product.recordKey),
          isTrue,
        );

        expect(
          find.byIcon(Icons.favorite_rounded),
          findsOneWidget,
        );

        expect(tapCount, 0);

        verify(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).called(1);
      },
    );

    // 16. Remove product from favorites.

    testWidgets(
      'removes product from favorites',
      (tester) async {
        final product = createProduct();

        when(
          () => repository.getFavoriteKeys(),
        ).thenAnswer(
          (_) async => [product.recordKey],
        );

        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenAnswer((_) async => false);

        await pumpCard(
          tester,
          product: product,
        );

        expect(
          find.byIcon(Icons.favorite_rounded),
          findsOneWidget,
        );

        await tester.tap(
          find.widgetWithIcon(
            IconButton,
            Icons.favorite_rounded,
          ),
        );

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state.isFavorite(product.recordKey),
          isFalse,
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsOneWidget,
        );

        verify(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).called(1);
      },
    );
  });
}