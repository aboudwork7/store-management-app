import 'dart:async';

import 'package:flutter/material.dart';
import '../core/constants/app_assets.dart';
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

import '../l10n/app_localizations.dart';

import 'app.dart';
import 'app_bloc_providers.dart';
import 'theme/app_theme.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const _BootstrapGate());
}

// Application services.

class _BootstrapData {
  final TokenStorage tokenStorage;
  final PreferencesService preferencesService;
  final ApiClient apiClient;
  final AppDatabase appDatabase;

  final AuthLocalDataSource authLocalDataSource;
  final AuthRemoteDataSource authRemoteDataSource;
  final AuthRepository authRepository;
  final AuthCubit authCubit;

  final SettingsRepository settingsRepository;
  final SettingsCubit settingsCubit;

  const _BootstrapData({
    required this.tokenStorage,
    required this.preferencesService,
    required this.apiClient,
    required this.appDatabase,
    required this.authLocalDataSource,
    required this.authRemoteDataSource,
    required this.authRepository,
    required this.authCubit,
    required this.settingsRepository,
    required this.settingsCubit,
  });

  Future<void> dispose() async {
    await authCubit.close();

    await settingsCubit.close();

    apiClient.dio.close(force: true);

    await appDatabase.close();
  }
}

// Application initialization screen.

class _BootstrapGate extends StatefulWidget {
  const _BootstrapGate();

  @override
  State<_BootstrapGate> createState() => _BootstrapGateState();
}

class _BootstrapGateState extends State<_BootstrapGate> {
  late Future<_BootstrapData> _initialization;

  _BootstrapData? _services;

  @override
  void initState() {
    super.initState();

    _initialization = _initialize();
  }

  // Initialize application services.

  Future<_BootstrapData> _initialize() async {
    final tokenStorage = TokenStorage();

    final preferencesService = PreferencesService();

    final appDatabase = AppDatabase();

    // Initialize settings repository and Cubit.

    final settingsRepository = SettingsRepository(preferencesService);

    final settingsCubit = SettingsCubit(settingsRepository);

    ApiClient? createdClient;
    AuthCubit? createdAuthCubit;

    try {
      // Load preferences before showing StoreApp.

      await settingsCubit.initialize();

      // Initialize database.

      await appDatabase.initialize();

      late final AuthCubit authCubit;

      // Initialize API client.

      final apiClient = ApiClient(
        tokenStorage: tokenStorage,

        onSessionExpired: () {
          authCubit.sessionExpired();
        },
      );

      createdClient = apiClient;

      // Initialize authentication data sources.

      final authLocalDataSource = AuthLocalDataSource(
        tokenStorage: tokenStorage,
      );

      final authRemoteDataSource = AuthRemoteDataSource(apiClient: apiClient);

      // Initialize authentication repository.

      final authRepository = AuthRepository(
        remoteDataSource: authRemoteDataSource,

        localDataSource: authLocalDataSource,
      );

      // Initialize authentication Cubit.

      authCubit = AuthCubit(authRepository: authRepository);

      createdAuthCubit = authCubit;

      // Collect application services.

      final data = _BootstrapData(
        tokenStorage: tokenStorage,
        preferencesService: preferencesService,
        apiClient: apiClient,
        appDatabase: appDatabase,
        authLocalDataSource: authLocalDataSource,
        authRemoteDataSource: authRemoteDataSource,
        authRepository: authRepository,
        authCubit: authCubit,
        settingsRepository: settingsRepository,
        settingsCubit: settingsCubit,
      );

      if (!mounted) {
        await data.dispose();

        return data;
      }

      _services = data;

      // Restore authentication session.

      unawaited(authCubit.restoreSession());

      return data;
    } catch (error) {
      if (createdAuthCubit != null && !createdAuthCubit.isClosed) {
        await createdAuthCubit.close();
      }

      if (!settingsCubit.isClosed) {
        await settingsCubit.close();
      }

      createdClient?.dio.close(force: true);

      await appDatabase.close();

      debugPrint('Startup failed: ${error.runtimeType}');

      rethrow;
    }
  }

  // Retry initialization.

  void _retry() {
    setState(() {
      _initialization = _initialize();
    });
  }

  @override
  void dispose() {
    final services = _services;

    if (services != null) {
      unawaited(services.dispose());
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_BootstrapData>(
      future: _initialization,

      builder: (context, snapshot) {
        final data = snapshot.data;

        if (snapshot.connectionState == ConnectionState.done && data != null) {
          return AppBlocProviders(
            tokenStorage: data.tokenStorage,

            preferencesService: data.preferencesService,

            apiClient: data.apiClient,

            appDatabase: data.appDatabase,

            authLocalDataSource: data.authLocalDataSource,

            authRemoteDataSource: data.authRemoteDataSource,

            authRepository: data.authRepository,

            authCubit: data.authCubit,

            settingsRepository: data.settingsRepository,

            settingsCubit: data.settingsCubit,

            child: const StoreApp(),
          );
        }

        final failed =
            snapshot.connectionState == ConnectionState.done &&
            snapshot.hasError;

        return MaterialApp(
          debugShowCheckedModeBanner: false,

          locale: const Locale('ar'),

          localizationsDelegates: AppLocalizations.localizationsDelegates,

          supportedLocales: AppLocalizations.supportedLocales,

          theme: AppTheme.lightTheme,

          darkTheme: AppTheme.darkTheme,

          home: Scaffold(
            body: Center(
              child: failed
                  ? Padding(
                      padding: const EdgeInsets.all(24),

                      child: Column(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          const Icon(Icons.error_outline, size: 48),

                          const SizedBox(height: 16),

                          const Text('تعذر تهيئة التطبيق'),

                          const SizedBox(height: 16),

                          FilledButton(
                            onPressed: _retry,

                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    )
                  : SizedBox.expand(
                      child: Stack(
                        fit: StackFit.expand,

                        children: [
                          const ColoredBox(color: Color(0xFF073A42)),

                          Image.asset(
                            AppAssets.splash,

                            fit: BoxFit.cover,

                            excludeFromSemantics: true,

                            errorBuilder: (context, error, stackTrace) {
                              return const Center(
                                child: Icon(
                                  Icons.storefront_rounded,
                                  size: 90,
                                  color: Color(0xFF78DCA7),
                                ),
                              );
                            },
                          ),

                          const SafeArea(
                            child: Align(
                              alignment: Alignment(0, 0.60),

                              child: CircularProgressIndicator(
                                color: Color(0xFF78DCA7),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}
