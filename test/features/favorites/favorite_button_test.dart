import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/products/data/models/product_model.dart';

import 'package:store/features/favorites/data/repositories/favorites_repository.dart';
import 'package:store/features/favorites/presentation/cubit/favorites_cubit.dart';
import 'package:store/features/favorites/presentation/cubit/favorites_state.dart';
import 'package:store/features/favorites/presentation/widgets/favorite_button.dart';

class MockFavoritesRepository extends Mock
    implements FavoritesRepository {}

void main() {
  late MockFavoritesRepository repository;
  late FavoritesCubit cubit;

  final product = ProductModel(
    recordKey: 'remote:1',
    remoteId: 1,
    title: 'Test Product',
    category: 'electronics',
    price: 100,
    stock: 20,
  );

  final otherProduct = ProductModel(
    recordKey: 'remote:2',
    remoteId: 2,
    title: 'Other Product',
    category: 'electronics',
    price: 200,
    stock: 10,
  );

  final buttonFinder = find.byType(IconButton);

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

  // Build favorite button.

  Future<void> pumpButton(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double iconSize = 24,
    bool initialize = true,
  }) async {
    if (initialize) {
      await cubit.initialize();
    }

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
              child: FavoriteButton(
                product: product,
                iconSize: iconSize,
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
      tester.element(
        find.byType(FavoriteButton),
      ),
    );
  }

  // Get current icon button.

  IconButton getButton(
    WidgetTester tester,
  ) {
    return tester.widget<IconButton>(
      buttonFinder,
    );
  }

  // Tap favorite button and process state changes.

  Future<void> tapButton(
    WidgetTester tester,
  ) async {
    await tester.tap(buttonFinder);

    await tester.pump();
    await tester.pump();
  }

  group('FavoriteButton - Appearance', () {
    // 1. Product is not a favorite.

    testWidgets(
      'displays outlined icon for non-favorite product',
      (tester) async {
        await pumpButton(tester);

        final l10n = localizations(tester);

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.favorite_rounded),
          findsNothing,
        );

        expect(
          getButton(tester).tooltip,
          l10n.addToFavorites,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );
      },
    );

    // 2. Product is already a favorite.

    testWidgets(
      'displays filled icon for favorite product',
      (tester) async {
        when(
          () => repository.getFavoriteKeys(),
        ).thenAnswer(
          (_) async => [product.recordKey],
        );

        await pumpButton(tester);

        final l10n = localizations(tester);

        expect(
          find.byIcon(Icons.favorite_rounded),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsNothing,
        );

        expect(
          getButton(tester).tooltip,
          l10n.removeFromFavorites,
        );

        final icon = tester.widget<Icon>(
          find.byIcon(Icons.favorite_rounded),
        );

        final theme = Theme.of(
          tester.element(
            find.byType(FavoriteButton),
          ),
        );

        expect(
          icon.color,
          theme.colorScheme.error,
        );
      },
    );

    // 3. Custom icon size.

    testWidgets(
      'supports custom icon size',
      (tester) async {
        await pumpButton(
          tester,
          iconSize: 32,
        );

        expect(
          getButton(tester).iconSize,
          32,
        );
      },
    );

    // 4. Arabic localization.

    testWidgets(
      'displays localized Arabic tooltip',
      (tester) async {
        await pumpButton(
          tester,
          locale: const Locale('ar'),
        );

        final l10n = localizations(tester);

        expect(
          getButton(tester).tooltip,
          l10n.addToFavorites,
        );

        expect(
          Directionality.of(
            tester.element(
              find.byType(FavoriteButton),
            ),
          ),
          TextDirection.rtl,
        );
      },
    );
  });

  group('FavoriteButton - Loading states', () {
    // 5. Initial state.

    testWidgets(
      'allows interaction before favorites initialization',
      (tester) async {
        await pumpButton(
          tester,
          initialize: false,
        );

        expect(
          cubit.state.keysStatus,
          FavoritesStatus.initial,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );

        verifyZeroInteractions(repository);
      },
    );

    // 6. Loading favorite keys.

    testWidgets(
      'disables button while loading favorite keys',
      (tester) async {
        final completer = Completer<List<String>>();

        when(
          () => repository.getFavoriteKeys(),
        ).thenAnswer(
          (_) => completer.future,
        );

        final request = cubit.initialize();

        await pumpButton(
          tester,
          initialize: false,
        );

        expect(
          cubit.state.keysStatus,
          FavoritesStatus.loading,
        );

        expect(
          getButton(tester).onPressed,
          isNull,
        );

        completer.complete([]);

        await tester.pump();

        await request;

        await tester.pumpAndSettle();

        expect(
          cubit.state.keysStatus,
          FavoritesStatus.success,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );
      },
    );

    // 7. Favorite keys loading failure.

    testWidgets(
      'enables button after loading failure',
      (tester) async {
        when(
          () => repository.getFavoriteKeys(),
        ).thenThrow(
          const ApiException(
            type: ApiErrorType.connection,
          ),
        );

        await pumpButton(tester);

        expect(
          cubit.state.keysStatus,
          FavoritesStatus.failure,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsOneWidget,
        );
      },
    );
  });

  group('FavoriteButton - Favorite operations', () {
    // 8. Add favorite.

    testWidgets(
      'adds product and updates favorite icon',
      (tester) async {
        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenAnswer((_) async => true);

        await pumpButton(tester);

        await tapButton(tester);

        await tester.pumpAndSettle();

        final l10n = localizations(tester);

        expect(
          cubit.state.isFavorite(product.recordKey),
          isTrue,
        );

        expect(
          find.byIcon(Icons.favorite_rounded),
          findsOneWidget,
        );

        expect(
          getButton(tester).tooltip,
          l10n.removeFromFavorites,
        );

        verify(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).called(1);
      },
    );

    // 9. Remove favorite.

    testWidgets(
      'removes product and updates favorite icon',
      (tester) async {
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

        await pumpButton(tester);

        await tapButton(tester);

        await tester.pumpAndSettle();

        final l10n = localizations(tester);

        expect(
          cubit.state.isFavorite(product.recordKey),
          isFalse,
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsOneWidget,
        );

        expect(
          getButton(tester).tooltip,
          l10n.addToFavorites,
        );

        verify(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).called(1);
      },
    );

    // 10. Pending favorite operation.

    testWidgets(
      'displays progress indicator while adding favorite',
      (tester) async {
        final completer = Completer<bool>();

        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpButton(tester);

        await tapButton(tester);

        expect(
          cubit.state.isPending(product.recordKey),
          isTrue,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
        );

        expect(
          getButton(tester).onPressed,
          isNull,
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsNothing,
        );

        completer.complete(true);

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state.isPending(product.recordKey),
          isFalse,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsNothing,
        );

        expect(
          find.byIcon(Icons.favorite_rounded),
          findsOneWidget,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );
      },
    );

    // 11. Prevent duplicate requests.

    testWidgets(
      'prevents duplicate favorite operations while pending',
      (tester) async {
        final completer = Completer<bool>();

        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpButton(tester);

        await tapButton(tester);

        expect(
          getButton(tester).onPressed,
          isNull,
        );

        await tester.tap(
          buttonFinder,
          warnIfMissed: false,
        );

        await tester.pump();

        completer.complete(true);

        await tester.pump();
        await tester.pumpAndSettle();

        verify(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).called(1);
      },
    );

    // 12. Failed favorite addition.

    testWidgets(
      'keeps outlined icon when adding favorite fails',
      (tester) async {
        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenThrow(
          const ApiException(
            type: ApiErrorType.unknown,
          ),
        );

        await pumpButton(tester);

        await tapButton(tester);

        await tester.pumpAndSettle();

        expect(
          cubit.state.isFavorite(product.recordKey),
          isFalse,
        );

        expect(
          cubit.state.mutationErrorType,
          ApiErrorType.unknown,
        );

        expect(
          cubit.state.mutationErrorKey,
          product.recordKey,
        );

        expect(
          cubit.state.isPending(product.recordKey),
          isFalse,
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsOneWidget,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );
      },
    );

    // 13. Failed favorite removal.

    testWidgets(
      'keeps filled icon when removing favorite fails',
      (tester) async {
        when(
          () => repository.getFavoriteKeys(),
        ).thenAnswer(
          (_) async => [product.recordKey],
        );

        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenThrow(
          const ApiException(
            type: ApiErrorType.unknown,
          ),
        );

        await pumpButton(tester);

        await tapButton(tester);

        await tester.pumpAndSettle();

        expect(
          cubit.state.isFavorite(product.recordKey),
          isTrue,
        );

        expect(
          cubit.state.mutationErrorType,
          ApiErrorType.unknown,
        );

        expect(
          find.byIcon(Icons.favorite_rounded),
          findsOneWidget,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );
      },
    );

    // 14. Independent product operations.

    testWidgets(
      'remains enabled while another product is pending',
      (tester) async {
        final completer = Completer<bool>();

        when(
          () => repository.toggleFavorite(
            otherProduct.recordKey,
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpButton(tester);

        final request = cubit.toggleFavorite(
          otherProduct,
        );

        await tester.pump();
        await tester.pump();

        expect(
          cubit.state.isPending(
            otherProduct.recordKey,
          ),
          isTrue,
        );

        expect(
          cubit.state.isPending(product.recordKey),
          isFalse,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsNothing,
        );

        completer.complete(true);

        await tester.pump();

        await request;

        await tester.pumpAndSettle();

        expect(
          cubit.state.isFavorite(
            otherProduct.recordKey,
          ),
          isTrue,
        );

        expect(
          cubit.state.isFavorite(product.recordKey),
          isFalse,
        );
      },
    );

    // 15. Pending favorite removal.

    testWidgets(
      'disables button during pending favorite removal',
      (tester) async {
        final completer = Completer<bool>();

        when(
          () => repository.getFavoriteKeys(),
        ).thenAnswer(
          (_) async => [product.recordKey],
        );

        when(
          () => repository.toggleFavorite(
            product.recordKey,
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpButton(tester);

        final l10n = localizations(tester);

        await tapButton(tester);

        expect(
          cubit.state.isPending(product.recordKey),
          isTrue,
        );

        expect(
          getButton(tester).onPressed,
          isNull,
        );

        expect(
          getButton(tester).tooltip,
          l10n.removeFromFavorites,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
        );

        completer.complete(false);

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state.isPending(product.recordKey),
          isFalse,
        );

        expect(
          cubit.state.isFavorite(product.recordKey),
          isFalse,
        );

        expect(
          find.byIcon(Icons.favorite_border_rounded),
          findsOneWidget,
        );

        expect(
          getButton(tester).onPressed,
          isNotNull,
        );
      },
    );
  });
}