import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite/sqflite.dart';

import 'package:store/app/app.dart';
import 'package:store/app/app_bloc_providers.dart';
import 'package:store/app/router/app_routes.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/network/api_client.dart';
import 'package:store/core/storage/preferences_service.dart';
import 'package:store/core/storage/secure_storage_service.dart';
import 'package:store/core/errors/exceptions.dart';

import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/auth/data/models/auth_user_model.dart';
import 'package:store/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:store/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:store/features/auth/data/repositories/auth_repository.dart';
import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/features/auth/presentation/screens/login_screen.dart';
import 'package:store/features/auth/presentation/screens/splash_screen.dart';

import 'package:store/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:store/features/dashboard/presentation/widgets/summary_card.dart';
import 'package:store/features/dashboard/presentation/cubit/dashboard_state.dart';

import 'package:store/features/favorites/data/dao/favorites_dao.dart';
import 'package:store/features/favorites/presentation/cubit/favorites_cubit.dart';
import 'package:store/features/favorites/presentation/cubit/favorites_state.dart';

import 'package:store/features/settings/data/models/settings_model.dart';
import 'package:store/features/settings/data/repositories/settings_repository.dart';
import 'package:store/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:store/features/settings/presentation/screens/settings_screen.dart';
import 'package:store/features/settings/presentation/screens/about_screen.dart';

import 'package:store/features/todos/presentation/screens/todos_screen.dart';

// Mock application services.

class MockAuthRepository extends Mock implements AuthRepository {}

class MockSettingsRepository extends Mock implements SettingsRepository {}

class MockTokenStorage extends Mock implements TokenStorage {}

class MockPreferencesService extends Mock implements PreferencesService {}

class MockApiClient extends Mock implements ApiClient {}

// Test accounts.

const firstUser = AuthUserModel(
  id: 1,
  username: 'testuser',
  firstName: 'Test',
  lastName: 'User',
  email: 'test@example.com',
);

const secondUser = AuthUserModel(
  id: 2,
  username: 'seconduser',
  firstName: 'Second',
  lastName: 'User',
  email: 'second@example.com',
);

// Mock API fixtures.

const productData = <String, dynamic>{
  'id': 1,
  'title': 'Integration Product',
  'description': 'Integration test product',
  'category': 'electronics',
  'price': 49.99,
  'rating': 4.5,
  'stock': 25,
  'thumbnail': '',
  'images': <String>[],
};

const customerData = <String, dynamic>{
  'id': 5,
  'firstName': 'Test',
  'lastName': 'Customer',
  'username': 'customer',
  'email': 'customer@example.com',
  'phone': '123456789',
  'gender': 'male',
  'age': 30,
  'image': '',
  'role': 'user',
};

const todoData = <String, dynamic>{
  'id': 1,
  'todo': 'Integration task',
  'completed': false,
  'userId': 5,
};

// Create paginated API response.

Map<String, dynamic> createPage(
  RequestOptions request,
  String key,
  List<Map<String, dynamic>> records,
) {
  final skip = int.tryParse('${request.queryParameters['skip'] ?? 0}') ?? 0;

  final limit = int.tryParse('${request.queryParameters['limit'] ?? 0}') ?? 0;

  final items = records.skip(skip);

  final page = limit == 0 ? items.toList() : items.take(limit).toList();

  return {key: page, 'total': records.length, 'skip': skip, 'limit': limit};
}

// Create a local API client with no real HTTP requests.

Dio createTestDio() {
  final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final path = options.uri.path;

        dynamic data;

        switch (path) {
          case '/products':
          case '/products/search':
          case '/products/category/electronics':
            data = createPage(options, 'products', [productData]);
            break;

          case '/products/1':
            data = productData;
            break;

          case '/products/categories':
            data = [
              {
                'slug': 'electronics',
                'name': 'Electronics',
                'url': 'https://test.invalid/products/category/electronics',
              },
            ];
            break;

          case '/products/category-list':
            data = ['electronics'];
            break;

          case '/users':
          case '/users/search':
          case '/users/filter':
            data = createPage(options, 'users', [customerData]);
            break;

          case '/users/5':
            data = customerData;
            break;

          case '/carts':
          case '/carts/user/5':
            data = createPage(options, 'carts', []);
            break;

          case '/todos':
          case '/todos/user/5':
            data = createPage(options, 'todos', [todoData]);
            break;

          case '/todos/1':
            data = todoData;
            break;

          default:
            handler.reject(
              DioException(
                requestOptions: options,

                type: DioExceptionType.badResponse,

                response: Response<dynamic>(
                  requestOptions: options,
                  statusCode: 404,
                  data: {'message': 'Unknown test endpoint'},
                ),
              ),
            );

            return;
        }

        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: data,
          ),
        );
      },
    ),
  );

  return dio;
}

// Integration test environment.

class TestEnvironment {
  final tokenStorage = MockTokenStorage();

  final preferencesService = MockPreferencesService();

  final apiClient = MockApiClient();

  final authRepository = MockAuthRepository();

  final settingsRepository = MockSettingsRepository();

  final database = AppDatabase(databasePath: inMemoryDatabasePath);

  late final Dio dio;

  late final AuthCubit authCubit;

  late final SettingsCubit settingsCubit;

  late final AuthLocalDataSource authLocalDataSource;

  late final AuthRemoteDataSource authRemoteDataSource;

  SettingsModel storedSettings = const SettingsModel(
    language: SettingsLanguage.english,
    theme: SettingsTheme.light,
  );

  TestEnvironment({AuthUserModel? restoredUser}) {
    dio = createTestDio();

    when(() => apiClient.dio).thenReturn(dio);

    when(
      () => authRepository.restoreSession(),
    ).thenAnswer((_) async => restoredUser);

    when(
      () => authRepository.login(username: 'testuser', password: 'password123'),
    ).thenAnswer((_) async => firstUser);

    when(
      () =>
          authRepository.login(username: 'seconduser', password: 'password123'),
    ).thenAnswer((_) async => secondUser);

    when(
      () =>
          authRepository.login(username: 'testuser', password: 'wrongpassword'),
    ).thenThrow(const ApiException(type: ApiErrorType.unauthorized));

    when(() => authRepository.logout()).thenAnswer((_) async {});

    when(
      () => settingsRepository.loadSettings(),
    ).thenAnswer((_) async => storedSettings);

    // Simulate preference persistence.

    for (final language in SettingsLanguage.values) {
      when(() => settingsRepository.saveLanguage(language)).thenAnswer((
        _,
      ) async {
        storedSettings = storedSettings.copyWith(language: language);
      });
    }

    for (final theme in SettingsTheme.values) {
      when(() => settingsRepository.saveTheme(theme)).thenAnswer((_) async {
        storedSettings = storedSettings.copyWith(theme: theme);
      });
    }

    for (final size in SettingsTextSize.values) {
      when(() => settingsRepository.saveTextSize(size)).thenAnswer((_) async {
        storedSettings = storedSettings.copyWith(textSize: size);
      });
    }

    authLocalDataSource = AuthLocalDataSource(tokenStorage: tokenStorage);

    authRemoteDataSource = AuthRemoteDataSource(apiClient: apiClient);

    authCubit = AuthCubit(authRepository: authRepository);

    settingsCubit = SettingsCubit(settingsRepository);
  }

  Future<void> initialize() async {
    await database.initialize();

    await settingsCubit.initialize();
  }

  Widget buildApp() {
    return AppBlocProviders(
      tokenStorage: tokenStorage,
      preferencesService: preferencesService,
      apiClient: apiClient,
      appDatabase: database,

      authLocalDataSource: authLocalDataSource,
      authRemoteDataSource: authRemoteDataSource,
      authRepository: authRepository,
      authCubit: authCubit,

      settingsRepository: settingsRepository,
      settingsCubit: settingsCubit,

      child: const StoreApp(),
    );
  }

  Future<void> dispose() async {
    await authCubit.close();

    await settingsCubit.close();

    dio.close(force: true);

    await database.close();
  }
}

// Wait for asynchronous UI changes with a bounded timeout.

Future<void> waitUntil(WidgetTester tester, bool Function() condition) async {
  for (int i = 0; i < 200; i++) {
    await tester.pump(const Duration(milliseconds: 100));

    if (condition()) {
      return;
    }
  }

  fail('Timed out waiting for application state');
}

// Mount the application.

Future<void> startApp(WidgetTester tester, TestEnvironment environment) async {
  unawaited(environment.authCubit.restoreSession());

  await tester.pumpWidget(environment.buildApp());

  await tester.pump();
}

// Wait for login screen.

Future<void> waitForLogin(WidgetTester tester) async {
  await waitUntil(tester, () => find.byType(LoginScreen).evaluate().isNotEmpty);

  await tester.pumpAndSettle();
}

// Wait for fully loaded dashboard.

Future<void> waitForDashboard(WidgetTester tester) async {
  await waitUntil(tester, () {
    final cards = tester
        .widgetList<SummaryCard>(find.byType(SummaryCard))
        .toList();

    return cards.length == 4 &&
        cards.every(
          (card) =>
              card.status == DashboardStatus.success ||
              card.status == DashboardStatus.failure,
        );
  });

  expect(find.byType(DashboardScreen), findsOneWidget);

  final cards = tester.widgetList<SummaryCard>(find.byType(SummaryCard));

  for (final card in cards) {
    expect(
      card.status,
      DashboardStatus.success,
      reason: 'Dashboard section: ${card.title}',
    );
  }

  await tester.pumpAndSettle();
}

// Get application localization.

AppLocalizations localizations(WidgetTester tester, Finder finder) {
  return AppLocalizations.of(tester.element(finder));
}

// Submit login through the real form.

Future<void> login(
  WidgetTester tester, {
  String username = 'testuser',
  String password = 'password123',
}) async {
  await tester.enterText(find.byType(TextField).at(0), username);

  await tester.enterText(find.byType(TextField).at(1), password);

  final button = find.byType(FilledButton);

  await tester.ensureVisible(button);

  await tester.tap(button);

  await tester.pump();
}

// Open dashboard navigation drawer.

Future<void> openDrawer(WidgetTester tester) async {
  final context = tester.element(find.byType(DashboardScreen));

  final tooltip = MaterialLocalizations.of(context).openAppDrawerTooltip;

  await tester.tap(find.byTooltip(tooltip));

  await tester.pumpAndSettle();
}

// Open drawer item.

Future<void> openDrawerItem(WidgetTester tester, String title) async {
  await openDrawer(tester);

  final item = find.descendant(
    of: find.byType(Drawer),

    matching: find.widgetWithText(ListTile, title),
  );

  await tester.scrollUntilVisible(
    item,
    150,
    scrollable: find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    ),
  );

  await tester.tap(item);

  await tester.pumpAndSettle();
}

// Select settings option.

Future<void> selectSetting(WidgetTester tester, String title) async {
  final item = find.widgetWithText(ListTile, title);

  await tester.scrollUntilVisible(
    item,
    150,
    scrollable: find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    ),
  );

  await tester.tap(item);

  await tester.pumpAndSettle();
}

// Logout using the actual dashboard dialog.

Future<void> logout(WidgetTester tester) async {
  final l10n = localizations(tester, find.byType(DashboardScreen));

  await openDrawerItem(tester, l10n.logout);

  expect(find.byType(AlertDialog), findsOneWidget);

  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),

      matching: find.widgetWithText(FilledButton, l10n.logout),
    ),
  );

  await waitForLogin(tester);
}

// Register an isolated integration test.

void appTest(
  String description,
  Future<void> Function(WidgetTester tester, TestEnvironment environment)
  body, {
  AuthUserModel? restoredUser,
}) {
  testWidgets(description, (tester) async {
    final environment = TestEnvironment(restoredUser: restoredUser);

    try {
      await environment.initialize();

      await body(tester, environment);
    } finally {
      // Dispose widgets before closing shared services.

      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pump();

      await environment.dispose();
    }
  });
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Application Integration Tests', () {
    // 1. Restore session without saved account.

    appTest('opens login screen when no session exists', (
      tester,
      environment,
    ) async {
      final completer = Completer<AuthUserModel?>();

      when(
        () => environment.authRepository.restoreSession(),
      ).thenAnswer((_) => completer.future);

      await startApp(tester, environment);

      expect(find.byType(SplashScreen), findsOneWidget);

      completer.complete(null);

      await waitForLogin(tester);

      expect(environment.authCubit.state, const AuthUnauthenticated());

      expect(find.byType(DashboardScreen), findsNothing);
    });

    // 2. Restore valid session.

    appTest(
      'restores authenticated session and loads dashboard',
      (tester, environment) async {
        await startApp(tester, environment);

        await waitForDashboard(tester);

        expect(
          environment.authCubit.state,
          const AuthAuthenticated(user: firstUser),
        );

        expect(find.text(firstUser.fullName), findsOneWidget);

        final l10n = localizations(tester, find.byType(DashboardScreen));

        final statistics = {
          for (final card in tester.widgetList<SummaryCard>(
            find.byType(SummaryCard),
          ))
            card.title: card.value,
        };

        expect(statistics[l10n.products], 1);
        expect(statistics[l10n.users], 1);
        expect(statistics[l10n.carts], 0);
        expect(statistics[l10n.tasks], 1);
      },
      restoredUser: firstUser,
    );

    // 3. Invalid login followed by successful login.

    appTest('rejects invalid credentials then accepts valid login', (
      tester,
      environment,
    ) async {
      await startApp(tester, environment);

      await waitForLogin(tester);

      final l10n = localizations(tester, find.byType(LoginScreen));

      await login(tester, password: 'wrongpassword');

      await waitUntil(tester, () => environment.authCubit.state is AuthFailure);

      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text(l10n.invalidCredentials), findsOneWidget);

      await login(tester);

      await waitForDashboard(tester);

      expect(
        environment.authCubit.state,
        const AuthAuthenticated(user: firstUser),
      );
    });

    // 4. Logout.

    appTest('logs out and returns to login screen', (
      tester,
      environment,
    ) async {
      await startApp(tester, environment);

      await waitForDashboard(tester);

      await logout(tester);

      expect(environment.authCubit.state, const AuthUnauthenticated());

      expect(find.byType(DashboardScreen), findsNothing);

      verify(() => environment.authRepository.logout()).called(1);
    }, restoredUser: firstUser);

    // 5. Navigate using dashboard tasks card.

    appTest('opens tasks from dashboard card and returns', (
      tester,
      environment,
    ) async {
      await startApp(tester, environment);

      await waitForDashboard(tester);

      final l10n = localizations(tester, find.byType(DashboardScreen));

      final taskCard = find.widgetWithText(SummaryCard, l10n.tasks);

      await tester.ensureVisible(taskCard);

      await tester.tap(taskCard);

      await waitUntil(
        tester,
        () => find.text('Integration task').evaluate().isNotEmpty,
      );

      await tester.pumpAndSettle();

      expect(find.byType(TodosScreen), findsOneWidget);

      Navigator.of(tester.element(find.byType(TodosScreen))).pop();

      await waitForDashboard(tester);
    }, restoredUser: firstUser);

    // 6. Apply global settings without losing navigation.

    appTest('applies language theme and text size globally', (
      tester,
      environment,
    ) async {
      await startApp(tester, environment);

      await waitForDashboard(tester);

      final dashboardL10n = localizations(tester, find.byType(DashboardScreen));

      await openDrawerItem(tester, dashboardL10n.settings);

      expect(find.byType(SettingsScreen), findsOneWidget);

      final originalScale = MediaQuery.textScalerOf(
        tester.element(find.byType(SettingsScreen)),
      ).scale(16);

      // Change application language.

      await selectSetting(tester, 'العربية');

      var context = tester.element(find.byType(SettingsScreen));

      expect(Localizations.localeOf(context).languageCode, 'ar');

      expect(Directionality.of(context), TextDirection.rtl);

      final l10n = AppLocalizations.of(context);

      // Apply dark theme.

      await selectSetting(tester, l10n.settingsThemeDark);

      context = tester.element(find.byType(SettingsScreen));

      expect(Theme.of(context).brightness, Brightness.dark);

      // Apply large text.

      await selectSetting(tester, l10n.settingsTextSizeLarge);

      context = tester.element(find.byType(SettingsScreen));

      final updatedScale = MediaQuery.textScalerOf(context).scale(16);

      expect(
        updatedScale,
        closeTo(originalScale * SettingsTextSize.large.scale, 0.001),
      );

      // Verify navigator remains on settings screen.

      expect(ModalRoute.of(context)?.settings.name, AppRoutes.settings);

      expect(environment.storedSettings.language, SettingsLanguage.arabic);

      expect(environment.storedSettings.theme, SettingsTheme.dark);

      expect(environment.storedSettings.textSize, SettingsTextSize.large);
    }, restoredUser: firstUser);

    // 7. Open About page.

    appTest('navigates from settings to about screen', (
      tester,
      environment,
    ) async {
      await startApp(tester, environment);

      await waitForDashboard(tester);

      final dashboardL10n = localizations(tester, find.byType(DashboardScreen));

      await openDrawerItem(tester, dashboardL10n.settings);

      final settingsL10n = localizations(tester, find.byType(SettingsScreen));

      await selectSetting(tester, settingsL10n.settingsAbout);

      expect(find.byType(AboutScreen), findsOneWidget);

      expect(
        ModalRoute.of(tester.element(find.byType(AboutScreen)))?.settings.name,
        AppRoutes.about,
      );
    }, restoredUser: firstUser);

    // 8. Account isolation.

    appTest(
      'isolates favorite products between authenticated accounts',
      (tester, environment) async {
        final dao = FavoritesDao(environment.database);

        // Add favorite for first account only.

        await dao.addFavorite(accountId: firstUser.id, productKey: 'remote:1');

        await startApp(tester, environment);

        await waitForDashboard(tester);

        final firstCubit = tester
            .element(find.byType(DashboardScreen))
            .read<FavoritesCubit>();

        await waitUntil(
          tester,
          () => firstCubit.state.keysStatus == FavoritesStatus.success,
        );

        expect(firstCubit.state.isFavorite('remote:1'), isTrue);

        // Logout first account.

        await logout(tester);

        expect(firstCubit.isClosed, isTrue);

        // Login using second account.

        await login(tester, username: 'seconduser');

        await waitForDashboard(tester);

        final secondCubit = tester
            .element(find.byType(DashboardScreen))
            .read<FavoritesCubit>();

        await waitUntil(
          tester,
          () => secondCubit.state.keysStatus == FavoritesStatus.success,
        );

        expect(identical(firstCubit, secondCubit), isFalse);

        expect(secondCubit.state.isFavorite('remote:1'), isFalse);

        // Verify first account data remains saved.

        expect(
          await dao.isFavorite(accountId: firstUser.id, productKey: 'remote:1'),
          isTrue,
        );

        expect(
          await dao.isFavorite(
            accountId: secondUser.id,
            productKey: 'remote:1',
          ),
          isFalse,
        );

        expect(
          environment.authCubit.state,
          const AuthAuthenticated(user: secondUser),
        );
      },
      restoredUser: firstUser,
    );
  });
}
