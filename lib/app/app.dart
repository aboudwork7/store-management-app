import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/database/app_database.dart';
import '../core/network/api_client.dart';

import '../features/auth/presentation/cubit/auth_cubit.dart';
import '../features/auth/presentation/cubit/auth_state.dart';

import '../features/favorites/data/dao/favorites_dao.dart';
import '../features/favorites/data/repositories/favorites_repository.dart';
import '../features/favorites/presentation/cubit/favorites_cubit.dart';

import '../features/products/data/dao/product_override_dao.dart';
import '../features/products/data/datasources/products_remote_datasource.dart';
import '../features/products/data/repositories/products_repository.dart';

import '../features/settings/data/models/settings_model.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/cubit/settings_state.dart';

import '../l10n/app_localizations.dart';

import 'theme/app_theme.dart';
import 'router/app_router.dart';
import 'router/app_routes.dart';

class StoreApp extends StatelessWidget {
  const StoreApp({super.key});

  // Resolve authentication route.

  String _getRoute(AuthState state) {
    if (state is AuthAuthenticated) {
      return AppRoutes.dashboard;
    }

    if (state is AuthInitial ||
        state is AuthCheckingSession ||
        state is AuthSessionFailure) {
      return AppRoutes.splash;
    }

    return AppRoutes.login;
  }

  // Convert settings theme to Flutter ThemeMode.

  ThemeMode _getThemeMode(
    SettingsTheme theme,
  ) {
    return switch (theme) {
      SettingsTheme.system => ThemeMode.system,

      SettingsTheme.light => ThemeMode.light,

      SettingsTheme.dark => ThemeMode.dark,
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
        AuthCubit,
        AuthState,
        ({String route, int? accountId})>(
      selector: (state) {
        return (
          route: _getRoute(state),

          accountId: state is AuthAuthenticated
              ? state.user.id
              : null,
        );
      },

      builder: (context, selection) {
        // Rebuild application when settings change.

        final app = BlocSelector<
            SettingsCubit,
            SettingsState,
            SettingsModel>(
          selector: (state) => state.settings,

          builder: (context, settings) {
            final routes = AppRouter.routes;

            return MaterialApp(
              // Keep the current navigator when
              // language, theme or text size changes.

              key: ValueKey(selection),

              debugShowCheckedModeBanner: false,

              onGenerateTitle: (context) =>
                  AppLocalizations.of(context).appTitle,

              // Application themes.

              theme: AppTheme.lightTheme,

              darkTheme: AppTheme.darkTheme,

              themeMode: _getThemeMode(
                settings.theme,
              ),

              // Application language.

              locale: Locale(
                settings.languageCode,
              ),

              localizationsDelegates:
                  AppLocalizations.localizationsDelegates,

              supportedLocales:
                  AppLocalizations.supportedLocales,

              // Application text scaling.

              builder: (context, child) {
                final mediaQuery =
                    MediaQuery.of(context);

                final textScaler =
                    settings.textScale == 1.0
                        ? mediaQuery.textScaler
                        : _PreferenceTextScaler(
                            mediaQuery.textScaler,
                            settings.textScale,
                          );

                return MediaQuery(
                  data: mediaQuery.copyWith(
                    textScaler: textScaler,
                  ),

                  child:
                      child ?? const SizedBox.shrink(),
                );
              },

              // Application routes.

              routes: routes,

              initialRoute: selection.route,

              onGenerateInitialRoutes: (initialRoute) {
                return [
                  MaterialPageRoute<void>(
                    settings: RouteSettings(
                      name: initialRoute,
                    ),

                    builder: routes[initialRoute]!,
                  ),
                ];
              },
            );
          },
        );

        final accountId = selection.accountId;

        // Do not create account-specific Cubits
        // before authentication.

        if (accountId == null) {
          return app;
        }

        // Favorites Cubit remains account-scoped.

        return BlocProvider<FavoritesCubit>(
          key: ValueKey<int>(accountId),

          lazy: false,

          create: (context) {
            final apiClient =
                context.read<ApiClient>();

            final appDatabase =
                context.read<AppDatabase>();

            final productsRepository =
                ProductsRepository(
              ProductsRemoteDataSource(
                apiClient.dio,
              ),

              ProductOverrideDao(
                appDatabase,
              ),

              accountId: accountId,
            );

            final favoritesRepository =
                FavoritesRepository(
              FavoritesDao(appDatabase),

              productsRepository,
            );

            final cubit = FavoritesCubit(
              favoritesRepository,
            );

            unawaited(
              cubit.initialize(),
            );

            return cubit;
          },

          child: app,
        );
      },
    );
  }
}

// Apply the preferred text size while preserving
// the system's accessibility text scaling.

class _PreferenceTextScaler extends TextScaler {
  final TextScaler base;
  final double factor;

  const _PreferenceTextScaler(
    this.base,
    this.factor,
  );

  @override
  double scale(double fontSize) {
    return base.scale(fontSize) * factor;
  }

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) {
    return other is _PreferenceTextScaler &&
        other.base == base &&
        other.factor == factor;
  }

  @override
  int get hashCode => Object.hash(
        base,
        factor,
      );
}