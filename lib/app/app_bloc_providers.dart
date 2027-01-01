import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/database/app_database.dart';
import '../core/network/api_client.dart';
import '../core/storage/preferences_service.dart';
import '../core/storage/secure_storage_service.dart';

import '../features/auth/data/datasources/auth_local_datasource.dart';
import '../features/auth/data/datasources/auth_remote_datasource.dart';
import '../features/auth/data/repositories/auth_repository.dart';
import '../features/auth/presentation/cubit/auth_cubit.dart';

import '../features/settings/data/repositories/settings_repository.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';

class AppBlocProviders extends StatelessWidget {
  final TokenStorage tokenStorage;
  final PreferencesService preferencesService;
  final ApiClient apiClient;
  final AppDatabase appDatabase;

  final AuthCubit authCubit;
  final AuthRepository authRepository;

  final AuthLocalDataSource authLocalDataSource;
  final AuthRemoteDataSource authRemoteDataSource;

  final SettingsRepository settingsRepository;
  final SettingsCubit settingsCubit;

  final Widget child;

  const AppBlocProviders({
    super.key,
    required this.tokenStorage,
    required this.preferencesService,
    required this.apiClient,
    required this.appDatabase,
    required this.authCubit,
    required this.authRepository,
    required this.authLocalDataSource,
    required this.authRemoteDataSource,
    required this.settingsRepository,
    required this.settingsCubit,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<TokenStorage>.value(
          value: tokenStorage,
        ),

        RepositoryProvider<PreferencesService>.value(
          value: preferencesService,
        ),

        RepositoryProvider<ApiClient>.value(
          value: apiClient,
        ),

        RepositoryProvider<AppDatabase>.value(
          value: appDatabase,
        ),

        RepositoryProvider<AuthLocalDataSource>.value(
          value: authLocalDataSource,
        ),

        RepositoryProvider<AuthRemoteDataSource>.value(
          value: authRemoteDataSource,
        ),

        RepositoryProvider<AuthRepository>.value(
          value: authRepository,
        ),

        RepositoryProvider<SettingsRepository>.value(
          value: settingsRepository,
        ),
      ],

      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>.value(
            value: authCubit,
          ),

          BlocProvider<SettingsCubit>.value(
            value: settingsCubit,
          ),
        ],

        child: child,
      ),
    );
  }
}