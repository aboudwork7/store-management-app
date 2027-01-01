import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/app/app.dart';
import 'package:store/app/router/app_routes.dart';
import 'package:store/l10n/app_localizations.dart';

import 'package:store/features/auth/data/models/auth_user_model.dart';
import 'package:store/features/auth/data/repositories/auth_repository.dart';

import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';

import 'package:store/features/auth/presentation/screens/splash_screen.dart';
import 'package:store/features/auth/presentation/screens/login_screen.dart';
import 'package:store/features/auth/presentation/widgets/login_form.dart';

import 'package:store/features/settings/data/models/settings_model.dart';
import 'package:store/features/settings/data/repositories/settings_repository.dart';
import 'package:store/features/settings/presentation/cubit/settings_cubit.dart';

class MockAuthRepository extends Mock
    implements AuthRepository {}

class MockSettingsRepository extends Mock
    implements SettingsRepository {}

void main() {
  testWidgets(
    'Navigates from splash to login when no session exists',
    (tester) async {
      tester.view.physicalSize = const Size(480, 900);
      tester.view.devicePixelRatio = 1;

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepository = MockAuthRepository();

      final settingsRepository =
          MockSettingsRepository();

      final sessionCompleter =
          Completer<AuthUserModel?>();

      // Simulate session restoration.

      when(
        () => authRepository.restoreSession(),
      ).thenAnswer(
        (_) => sessionCompleter.future,
      );

      // Load default settings.

      when(
        () => settingsRepository.loadSettings(),
      ).thenAnswer(
        (_) async => SettingsModel.defaults,
      );

      final authCubit = AuthCubit(
        authRepository: authRepository,
      );

      final settingsCubit = SettingsCubit(
        settingsRepository,
      );

      addTearDown(authCubit.close);
      addTearDown(settingsCubit.close);

      await settingsCubit.initialize();

      // Start session restoration.

      final request = authCubit.restoreSession();

      // Build application with required providers.

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>.value(
              value: authCubit,
            ),

            BlocProvider<SettingsCubit>.value(
              value: settingsCubit,
            ),
          ],

          child: const StoreApp(),
        ),
      );

      await tester.pump();

      // Verify splash screen while checking session.

      expect(
        authCubit.state,
        const AuthCheckingSession(),
      );

      expect(
        find.byType(SplashScreen),
        findsOneWidget,
      );

      expect(
        find.byType(LoginScreen),
        findsNothing,
      );

      // Complete restoration without an active session.

      sessionCompleter.complete(null);

      await tester.pump();

      await request;

      await tester.pumpAndSettle();

      // Verify authentication state.

      expect(
        authCubit.state,
        const AuthUnauthenticated(),
      );

      // Verify navigation.

      expect(
        find.byType(SplashScreen),
        findsNothing,
      );

      expect(
        find.byType(LoginScreen),
        findsOneWidget,
      );

      expect(
        find.byType(LoginForm),
        findsOneWidget,
      );

      final context = tester.element(
        find.byType(LoginScreen),
      );

      expect(
        ModalRoute.of(context)?.settings.name,
        AppRoutes.login,
      );

      final l10n = AppLocalizations.of(context);

      expect(
        find.text(l10n.login),
        findsOneWidget,
      );

      expect(
        Directionality.of(context),
        TextDirection.rtl,
      );

      verify(
        () => authRepository.restoreSession(),
      ).called(1);

      expect(
        tester.takeException(),
        isNull,
      );
    },
  );
}