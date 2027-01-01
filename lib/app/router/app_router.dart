import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/core/database/app_database.dart';
import 'package:store/core/network/api_client.dart';

// Authentication

import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/features/auth/presentation/screens/splash_screen.dart';
import 'package:store/features/auth/presentation/screens/login_screen.dart';

// Dashboard

import 'package:store/features/dashboard/presentation/screens/dashboard_screen.dart';

// Favorites

import 'package:store/features/favorites/presentation/screens/favorites_screen.dart';

// Products

import 'package:store/features/products/data/models/product_model.dart';
import 'package:store/features/products/data/dao/product_override_dao.dart';
import 'package:store/features/products/data/datasources/products_remote_datasource.dart';
import 'package:store/features/products/data/repositories/products_repository.dart';
import 'package:store/features/products/presentation/screens/products_screen.dart';
import 'package:store/features/products/presentation/screens/product_details_screen.dart';
import 'package:store/features/products/presentation/screens/product_form_screen.dart';

// Users

import 'package:store/features/users/data/models/user_model.dart';
import 'package:store/features/users/data/dao/user_override_dao.dart';
import 'package:store/features/users/data/datasources/users_remote_datasource.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';
import 'package:store/features/users/presentation/screens/users_screen.dart';
import 'package:store/features/users/presentation/screens/user_details_screen.dart';
import 'package:store/features/users/presentation/screens/user_form_screen.dart';

// Carts

import 'package:store/features/carts/data/dao/cart_draft_dao.dart';
import 'package:store/features/carts/data/datasources/carts_remote_datasource.dart';
import 'package:store/features/carts/data/models/cart_model.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';
import 'package:store/features/carts/presentation/screens/carts_screen.dart';
import 'package:store/features/carts/presentation/screens/cart_details_screen.dart';
import 'package:store/features/carts/presentation/screens/cart_editor_screen.dart';

// Invoices

import 'package:store/features/invoices/data/dao/invoice_dao.dart';
import 'package:store/features/invoices/data/repositories/invoices_repository.dart';
import 'package:store/features/invoices/presentation/screens/invoices_screen.dart';
import 'package:store/features/invoices/presentation/screens/invoice_details_screen.dart';

// Todos

import 'package:store/features/todos/data/dao/todo_override_dao.dart';
import 'package:store/features/todos/data/datasources/todos_remote_datasource.dart';
import 'package:store/features/todos/data/models/todo_model.dart';
import 'package:store/features/todos/data/repositories/todos_repository.dart';
import 'package:store/features/todos/presentation/screens/todos_screen.dart';
import 'package:store/features/todos/presentation/screens/todo_form_screen.dart';

import 'package:store/l10n/app_localizations.dart';

import 'app_routes.dart';

import 'package:store/features/settings/presentation/screens/settings_screen.dart';
import 'package:store/features/settings/presentation/screens/about_screen.dart';

class AppRouter {
  AppRouter._();

  // Create account-scoped carts repository.

  static CartsRepository? _createCartsRepository(
    BuildContext context,
  ) {
    final authState =
        context.read<AuthCubit>().state;

    if (authState is! AuthAuthenticated) {
      return null;
    }

    final accountId = authState.user.id;

    if (accountId <= 0) {
      return null;
    }

    final apiClient = context.read<ApiClient>();
    final database = context.read<AppDatabase>();

    final productsRepository = ProductsRepository(
      ProductsRemoteDataSource(apiClient.dio),
      ProductOverrideDao(database),
      accountId: accountId,
    );

    final usersRepository = UsersRepository(
      UsersRemoteDataSource(apiClient.dio),
      UserOverrideDao(database),
      accountId: accountId,
    );

    return CartsRepository(
      CartsRemoteDataSource(apiClient.dio),
      CartDraftDao(database),
      productsRepository,
      usersRepository,
      accountId: accountId,
    );
  }

  // Create invoices repository.

  static InvoicesRepository? _createInvoicesRepository(
    BuildContext context, {
    CartsRepository? cartsRepository,
  }) {
    final repository =
        cartsRepository ??
        _createCartsRepository(context);

    if (repository == null) {
      return null;
    }

    final database = context.read<AppDatabase>();

    return InvoicesRepository(
      InvoiceDao(database),
      repository,
      accountId: repository.accountId,
    );
  }

  // Create account-scoped todos dependencies.

  static ({
    TodosRepository repository,
    UsersRepository usersRepository,
  })? _createTodosDependencies(
    BuildContext context,
  ) {
    final authState =
        context.read<AuthCubit>().state;

    if (authState is! AuthAuthenticated) {
      return null;
    }

    final accountId = authState.user.id;

    if (accountId <= 0) {
      return null;
    }

    final apiClient = context.read<ApiClient>();
    final database = context.read<AppDatabase>();

    final usersRepository = UsersRepository(
      UsersRemoteDataSource(apiClient.dio),
      UserOverrideDao(database),
      accountId: accountId,
    );

    final repository = TodosRepository(
      TodosRemoteDataSource(apiClient.dio),
      TodoOverrideDao(database),
      usersRepository,
      accountId: accountId,
    );

    return (
      repository: repository,
      usersRepository: usersRepository,
    );
  }

  // Application routes.

  static Map<String, WidgetBuilder> get routes => {

// Settings

AppRoutes.settings: (_) => const SettingsScreen(),

AppRoutes.about: (_) => const AboutScreen(),
        // Authentication

        AppRoutes.splash: (_) =>
            const SplashScreen(),

        AppRoutes.login: (_) =>
            const LoginScreen(),

        // Dashboard

        AppRoutes.dashboard: (_) =>
            const DashboardScreen(),

        // Favorites

        AppRoutes.favorites: (_) =>
            const FavoritesScreen(),

        // Products

        AppRoutes.products: (_) =>
            const ProductsScreen(),

        AppRoutes.productDetails: (context) {
          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments is! String ||
              arguments.trim().isEmpty) {
            return const _InvalidRouteScreen();
          }

          return ProductDetailsScreen(
            recordKey: arguments,
          );
        },

        AppRoutes.productForm: (context) {
          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments == null) {
            return const ProductFormScreen();
          }

          if (arguments is ProductModel) {
            return ProductFormScreen(
              product: arguments,
            );
          }

          return const _InvalidRouteScreen();
        },

        // Users

        AppRoutes.users: (_) =>
            const UsersScreen(),

        AppRoutes.userDetails: (context) {
          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments is! String ||
              arguments.trim().isEmpty) {
            return const _InvalidRouteScreen();
          }

          return UserDetailsScreen(
            recordKey: arguments,
          );
        },

        AppRoutes.userForm: (context) {
          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments == null) {
            return const UserFormScreen();
          }

          if (arguments is UserModel) {
            return UserFormScreen(
              user: arguments,
            );
          }

          return const _InvalidRouteScreen();
        },

        // Carts

        AppRoutes.carts: (context) {
          final repository =
              _createCartsRepository(context);

          if (repository == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          return CartsScreen(
            repository: repository,
          );
        },

        // Cart details

        AppRoutes.cartDetails: (context) {
          final repository =
              _createCartsRepository(context);

          if (repository == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments is! String ||
              !RegExp(
                r'^(remote|local):[1-9]\d*$',
              ).hasMatch(arguments)) {
            return const _InvalidRouteScreen();
          }

          final invoicesRepository =
              _createInvoicesRepository(
            context,
            cartsRepository: repository,
          );

          if (invoicesRepository == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          return CartDetailsScreen(
            repository: repository,

            invoicesRepository: invoicesRepository,

            recordKey: arguments,
          );
        },

        // Cart editor

        AppRoutes.cartEditor: (context) {
          final repository =
              _createCartsRepository(context);

          if (repository == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments == null) {
            return CartEditorScreen(
              repository: repository,
            );
          }

          if (arguments is int && arguments > 0) {
            return CartEditorScreen(
              repository: repository,

              cartId: arguments,
            );
          }

          if (arguments is CartModel) {
            return CartEditorScreen(
              repository: repository,

              remoteCart: arguments,
            );
          }

          return const _InvalidRouteScreen();
        },

        // Invoices

        AppRoutes.invoices: (context) {
          final repository =
              _createInvoicesRepository(context);

          if (repository == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          return InvoicesScreen(
            repository: repository,
          );
        },

        // Invoice details

        AppRoutes.invoiceDetails: (context) {
          final repository =
              _createInvoicesRepository(context);

          if (repository == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments is! int || arguments <= 0) {
            return const _InvalidRouteScreen();
          }

          return InvoiceDetailsScreen(
            repository: repository,

            invoiceId: arguments,
          );
        },

        // Todos

        AppRoutes.todos: (context) {
          final dependencies =
              _createTodosDependencies(context);

          if (dependencies == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          return TodosScreen(
            repository: dependencies.repository,

            usersRepository:
                dependencies.usersRepository,
          );
        },

        // Create or edit todo

        AppRoutes.todoForm: (context) {
          final dependencies =
              _createTodosDependencies(context);

          if (dependencies == null) {
            return const _InvalidRouteScreen(
              unauthorized: true,
            );
          }

          final arguments =
              ModalRoute.of(context)?.settings.arguments;

          if (arguments != null &&
              arguments is! TodoModel) {
            return const _InvalidRouteScreen();
          }

          return TodoFormScreen(
            repository: dependencies.repository,

            usersRepository:
                dependencies.usersRepository,

            todo: arguments is TodoModel
                ? arguments
                : null,
          );
        },
      };
}

// Invalid route screen.

class _InvalidRouteScreen extends StatelessWidget {
  final bool unauthorized;

  const _InvalidRouteScreen({
    this.unauthorized = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.error),
      ),

      body: Center(
        child: Text(
          unauthorized
              ? l10n.unauthorizedError
              : l10n.notFoundError,
        ),
      ),
    );
  }
}