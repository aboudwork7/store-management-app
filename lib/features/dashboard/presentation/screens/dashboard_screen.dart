import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:store/app/router/app_routes.dart';
import 'package:store/core/network/api_client.dart';
import 'package:store/core/database/app_database.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';

import 'package:store/features/products/data/dao/product_override_dao.dart';
import 'package:store/features/products/data/datasources/products_remote_datasource.dart';
import 'package:store/features/products/data/repositories/products_repository.dart';

import 'package:store/features/users/data/dao/user_override_dao.dart';
import 'package:store/features/users/data/datasources/users_remote_datasource.dart';
import 'package:store/features/users/data/repositories/users_repository.dart';

import 'package:store/features/carts/data/dao/cart_draft_dao.dart';
import 'package:store/features/carts/data/datasources/carts_remote_datasource.dart';
import 'package:store/features/carts/data/repositories/carts_repository.dart';

import 'package:store/features/todos/data/dao/todo_override_dao.dart';
import 'package:store/features/todos/data/datasources/todos_remote_datasource.dart';
import 'package:store/features/todos/data/repositories/todos_repository.dart';

import '../../data/repositories/dashboard_repository.dart';

import '../cubit/dashboard_cubit.dart';
import '../cubit/dashboard_state.dart';

import '../widgets/summary_card.dart';
import '../widgets/category_distribution.dart';
import '../widgets/low_stock_section.dart';
import '../widgets/tasks_summary.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;

    if (authState is! AuthAuthenticated ||
        authState.user.id <= 0) {
      return Scaffold(
        body: Center(
          child: Text(
            AppLocalizations.of(context)
                .unauthorizedError,
          ),
        ),
      );
    }

    final accountId = authState.user.id;

    return BlocProvider<DashboardCubit>(
      key: ValueKey<int>(accountId),

      create: (context) {
        final apiClient =
            context.read<ApiClient>();

        final database =
            context.read<AppDatabase>();

        final productsRepository =
            ProductsRepository(
          ProductsRemoteDataSource(
            apiClient.dio,
          ),
          ProductOverrideDao(database),
          accountId: accountId,
        );

        final usersRepository =
            UsersRepository(
          UsersRemoteDataSource(
            apiClient.dio,
          ),
          UserOverrideDao(database),
          accountId: accountId,
        );

        final cartsRepository =
            CartsRepository(
          CartsRemoteDataSource(
            apiClient.dio,
          ),
          CartDraftDao(database),
          productsRepository,
          usersRepository,
          accountId: accountId,
        );

        final todosRepository =
            TodosRepository(
          TodosRemoteDataSource(
            apiClient.dio,
          ),
          TodoOverrideDao(database),
          usersRepository,
          accountId: accountId,
        );

        final dashboardRepository =
            DashboardRepository(
          productsRepository:
              productsRepository,
          usersRepository:
              usersRepository,
          cartsRepository:
              cartsRepository,
          todosRepository:
              todosRepository,
        );

        return DashboardCubit(
          dashboardRepository:
              dashboardRepository,
        )..loadDashboard();
      },

      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView();

  // Open a section and refresh its statistics on return.

  Future<void> _openSection(
    BuildContext context,
    String route, {
    Object? arguments,
    bool fromDrawer = false,
  }) async {
    final navigator = Navigator.of(context);

    final cubit =
        context.read<DashboardCubit>();

    if (fromDrawer) {
      navigator.pop<dynamic>();
    }

    await navigator.pushNamed<dynamic>(
      route,
      arguments: arguments,
    );

    if (!context.mounted || cubit.isClosed) {
      return;
    }

    switch (route) {
      case AppRoutes.products:
      case AppRoutes.productDetails:
      case AppRoutes.favorites:
        await cubit.loadProducts();
        break;

      case AppRoutes.users:
        await cubit.loadUsers();
        break;

      case AppRoutes.carts:
      case AppRoutes.invoices:
        await cubit.loadCarts();
        break;

      case AppRoutes.todos:
        await cubit.loadTasks();
        break;

      default:
        break;
    }
  }

  // Open a screen from the navigation drawer.

  Future<void> _openFromDrawer(
    BuildContext context,
    String route,
  ) {
    return _openSection(
      context,
      route,
      fromDrawer: true,
    );
  }

  // Reusable clickable summary card.

  Widget _summaryTile(
    BuildContext context, {
    required double width,
    required String route,
    required Widget child,
  }) {
    return SizedBox(
      width: width,

      child: InkWell(
        borderRadius: BorderRadius.circular(16),

        onTap: () => _openSection(
          context,
          route,
        ),

        child: child,
      ),
    );
  }

  // Confirm logout.

  Future<void> _confirmLogout(
    BuildContext context,
  ) async {
    final l10n = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.logout),

          content: Text(
            l10n.logoutConfirmation,
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop<bool>(
                  dialogContext,
                  false,
                );
              },

              child: Text(l10n.cancel),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop<bool>(
                  dialogContext,
                  true,
                );
              },

              child: Text(l10n.logout),
            ),
          ],
        );
      },
    );

    if (!context.mounted) return;

    if (confirmed == true) {
      await context
          .read<AuthCubit>()
          .logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final authState =
        context.watch<AuthCubit>().state;

    if (authState is! AuthAuthenticated) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final user = authState.user;

    return Scaffold(
      backgroundColor: colorScheme.surface,

      // App bar.

      appBar: AppBar(
        title: Text(
          l10n.appTitle,

          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),

        actions: [
          IconButton(
            tooltip: l10n.refresh,

            onPressed: () {
              context
                  .read<DashboardCubit>()
                  .refreshDashboard();
            },

            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),

          const SizedBox(width: 8),
        ],
      ),

      // Navigation drawer.

      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,

            children: [
              UserAccountsDrawerHeader(
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                ),

                currentAccountPicture: CircleAvatar(
                  backgroundColor:
                      colorScheme.primaryContainer,

                  child: Icon(
                    Icons.person_rounded,
                    size: 38,
                    color:
                        colorScheme.onPrimaryContainer,
                  ),
                ),

                accountName: Text(
                  user.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                accountEmail: Text(
                  user.email,
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),

              // Dashboard.

              ListTile(
                leading: const Icon(
                  Icons.dashboard_rounded,
                ),

                title: Text(l10n.dashboard),
                selected: true,

                onTap: () {
                  Navigator.pop<dynamic>(context);
                },
              ),

              // Products.

              ListTile(
                leading: const Icon(
                  Icons.inventory_2_outlined,
                ),

                title: Text(l10n.products),

                onTap: () => _openFromDrawer(
                  context,
                  AppRoutes.products,
                ),
              ),

              // Users.

              ListTile(
                leading: const Icon(
                  Icons.people_outline_rounded,
                ),

                title: Text(l10n.users),

                onTap: () => _openFromDrawer(
                  context,
                  AppRoutes.users,
                ),
              ),

              // Favorites.

              ListTile(
                leading: const Icon(
                  Icons.favorite_border_rounded,
                ),

                title: Text(l10n.favorites),

                onTap: () => _openFromDrawer(
                  context,
                  AppRoutes.favorites,
                ),
              ),

              // Carts.

              ListTile(
                leading: const Icon(
                  Icons.shopping_cart_outlined,
                ),

                title: Text(l10n.carts),

                onTap: () => _openFromDrawer(
                  context,
                  AppRoutes.carts,
                ),
              ),

              // Invoices.

              ListTile(
                leading: const Icon(
                  Icons.receipt_long_outlined,
                ),

                title: Text(l10n.invoices),

                onTap: () => _openFromDrawer(
                  context,
                  AppRoutes.invoices,
                ),
              ),

              // Tasks.

              ListTile(
                leading: const Icon(
                  Icons.task_alt_rounded,
                ),

                title: Text(l10n.tasks),

                onTap: () => _openFromDrawer(
                  context,
                  AppRoutes.todos,
                ),
              ),

              const Divider(),

              // Settings.

              ListTile(
                leading: const Icon(
                  Icons.settings_outlined,
                ),

                title: Text(l10n.settings),

                onTap: () => _openFromDrawer(
                  context,
                  AppRoutes.settings,
                ),
              ),

              // Logout.

              ListTile(
                leading: Icon(
                  Icons.logout_rounded,
                  color: colorScheme.error,
                ),

                title: Text(
                  l10n.logout,

                  style: TextStyle(
                    color: colorScheme.error,
                  ),
                ),

                onTap: () async {
                  Navigator.pop<dynamic>(context);

                  await _confirmLogout(context);
                },
              ),
            ],
          ),
        ),
      ),

      // Dashboard content.

      body: SafeArea(
        child: BlocBuilder<
            DashboardCubit,
            DashboardState>(
          builder: (context, state) {
            final cubit =
                context.read<DashboardCubit>();

            final summary = state.summary;

            return RefreshIndicator(
              onRefresh: cubit.refreshDashboard,

              child: SingleChildScrollView(
                physics:
                    const AlwaysScrollableScrollPhysics(),

                padding: const EdgeInsets.all(16),

                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 1100,
                    ),

                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,

                      children: [
                        // Welcome section.

                        Container(
                          padding:
                              const EdgeInsets.all(22),

                          decoration: BoxDecoration(
                            color: colorScheme.primary,

                            borderRadius:
                                BorderRadius.circular(22),
                          ),

                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,

                                  children: [
                                    Text(
                                      l10n.welcomeBack,

                                      style: theme
                                          .textTheme
                                          .bodyLarge
                                          ?.copyWith(
                                        color: colorScheme
                                            .onPrimary
                                            .withValues(
                                              alpha: 0.85,
                                            ),
                                      ),
                                    ),

                                    const SizedBox(
                                      height: 8,
                                    ),

                                    Text(
                                      user.fullName,
                                      maxLines: 2,

                                      overflow:
                                          TextOverflow.ellipsis,

                                      style: theme
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                        color: colorScheme
                                            .onPrimary,

                                        fontWeight:
                                            FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(width: 12),

                              Icon(
                                Icons.storefront_rounded,
                                size: 58,

                                color: colorScheme
                                    .onPrimary
                                    .withValues(
                                      alpha: 0.85,
                                    ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Dashboard title.

                        Text(
                          l10n.dashboard,

                          style: theme.textTheme.titleLarge
                              ?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Retry failed sections.

                        if (state.hasFullError ||
                            state.hasPartialError) ...[
                          Align(
                            alignment:
                                AlignmentDirectional
                                    .centerStart,

                            child: OutlinedButton.icon(
                              onPressed:
                                  cubit.retryFailedSections,

                              icon: const Icon(
                                Icons.refresh_rounded,
                              ),

                              label: Text(l10n.retry),
                            ),
                          ),

                          const SizedBox(height: 16),
                        ],

                        // Summary cards.

                        LayoutBuilder(
                          builder: (context, constraints) {
                            const spacing = 12.0;

                            final width =
                                constraints.maxWidth;

                            final textScale =
                                MediaQuery.textScalerOf(
                                      context,
                                    ).scale(16) /
                                    16;

                            final columns =
                                width >= 850 &&
                                        textScale <= 1.3
                                    ? 4
                                    : width >= 300 &&
                                            textScale <= 1.5
                                        ? 2
                                        : 1;

                            final cardWidth =
                                (width -
                                        spacing *
                                            (columns - 1)) /
                                    columns;

                            return Wrap(
                              spacing: spacing,
                              runSpacing: spacing,

                              children: [
                                // Products card.

                                _summaryTile(
                                  context,
                                  width: cardWidth,
                                  route: AppRoutes.products,

                                  child: SummaryCard(
                                    title: l10n.products,

                                    value:
                                        summary.totalProducts,

                                    icon: Icons
                                        .inventory_2_outlined,

                                    color:
                                        colorScheme.primary,

                                    status: state.statusOf(
                                      DashboardSection.products,
                                    ),

                                    onRetry:
                                        cubit.loadProducts,
                                  ),
                                ),

                                // Users card.

                                _summaryTile(
                                  context,
                                  width: cardWidth,
                                  route: AppRoutes.users,

                                  child: SummaryCard(
                                    title: l10n.users,

                                    value:
                                        summary.totalUsers,

                                    icon: Icons
                                        .people_outline_rounded,

                                    color: Colors.blue,

                                    status: state.statusOf(
                                      DashboardSection.users,
                                    ),

                                    onRetry: cubit.loadUsers,
                                  ),
                                ),

                                // Carts card.

                                _summaryTile(
                                  context,
                                  width: cardWidth,
                                  route: AppRoutes.carts,

                                  child: SummaryCard(
                                    title: l10n.carts,

                                    value:
                                        summary.totalCarts,

                                    icon: Icons
                                        .shopping_cart_outlined,

                                    color: Colors.orange,

                                    status: state.statusOf(
                                      DashboardSection.carts,
                                    ),

                                    onRetry: cubit.loadCarts,
                                  ),
                                ),

                                // Tasks card.

                                _summaryTile(
                                  context,
                                  width: cardWidth,
                                  route: AppRoutes.todos,

                                  child: SummaryCard(
                                    title: l10n.tasks,

                                    value:
                                        summary.totalTasks,

                                    icon:
                                        Icons.task_alt_rounded,

                                    color: Colors.purple,

                                    status: state.statusOf(
                                      DashboardSection.tasks,
                                    ),

                                    onRetry: cubit.loadTasks,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: 24),

                        // Category distribution.

                        CategoryDistribution(
                          categories:
                              summary.categoryDistribution,

                          status: state.statusOf(
                            DashboardSection.products,
                          ),

                          onRetry: cubit.loadProducts,
                        ),

                        const SizedBox(height: 20),

                        // Low stock products.

                        LowStockSection(
                          products:
                              summary.lowStockProducts,

                          status: state.statusOf(
                            DashboardSection.products,
                          ),

                          onRetry: cubit.loadProducts,

                          onProductTap: (recordKey) =>
                              _openSection(
                            context,
                            AppRoutes.productDetails,
                            arguments: recordKey,
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Tasks summary.

                        TasksSummary(
                          completedTasks:
                              summary.completedTasks,

                          pendingTasks:
                              summary.pendingTasks,

                          status: state.statusOf(
                            DashboardSection.tasks,
                          ),

                          onRetry: cubit.loadTasks,
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}