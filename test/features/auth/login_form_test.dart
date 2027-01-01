import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/l10n/app_localizations.dart';
import 'package:store/features/auth/data/models/auth_user_model.dart';
import 'package:store/features/auth/data/repositories/auth_repository.dart';
import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';
import 'package:store/features/auth/presentation/screens/login_screen.dart';
import 'package:store/features/auth/presentation/widgets/login_form.dart';

class MockAuthRepository extends Mock
    implements AuthRepository {}

void main() {
  late MockAuthRepository repository;
  late AuthCubit cubit;

  const user = AuthUserModel(
    id: 1,
    username: 'testuser',
    firstName: 'Test',
    lastName: 'User',
    email: 'test@example.com',
  );

  final usernameField = find.byType(TextField).at(0);
  final passwordField = find.byType(TextField).at(1);
  final loginButton = find.byType(FilledButton);

  setUp(() {
    repository = MockAuthRepository();

    cubit = AuthCubit(
      authRepository: repository,
    );
  });

  tearDown(() async {
    await cubit.close();
  });

  // Build login screen.

  Future<void> pumpLogin(
    WidgetTester tester, {
    Locale locale = const Locale('ar'),
  }) async {
    tester.view.physicalSize = const Size(480, 900);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      BlocProvider<AuthCubit>.value(
        value: cubit,
        child: MaterialApp(
          locale: locale,

          localizationsDelegates:
              AppLocalizations.localizationsDelegates,

          supportedLocales:
              AppLocalizations.supportedLocales,

          home: const LoginScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  // Get current localization.

  AppLocalizations localizations(
    WidgetTester tester,
  ) {
    return AppLocalizations.of(
      tester.element(find.byType(LoginForm)),
    );
  }

  // Enter login credentials.

  Future<void> enterCredentials(
    WidgetTester tester, {
    String username = 'testuser',
    String password = 'password123',
  }) async {
    await tester.enterText(
      usernameField,
      username,
    );

    await tester.enterText(
      passwordField,
      password,
    );
  }

  // Submit login form.

  Future<void> submitLogin(
    WidgetTester tester,
  ) async {
    await tester.ensureVisible(loginButton);

    await tester.tap(loginButton);

    await tester.pump();
  }

  group('LoginForm - Localization', () {
    // 1. Arabic localization.

    testWidgets(
      'displays Arabic login form with RTL direction',
      (tester) async {
        await pumpLogin(tester);

        expect(
          find.byType(TextFormField),
          findsNWidgets(2),
        );

        expect(
          find.text('اسم المستخدم'),
          findsOneWidget,
        );

        expect(
          find.text('كلمة المرور'),
          findsOneWidget,
        );

        expect(
          find.text('تسجيل الدخول'),
          findsOneWidget,
        );

        expect(
          Directionality.of(
            tester.element(find.byType(LoginForm)),
          ),
          TextDirection.rtl,
        );
      },
    );

    // 2. English localization.

    testWidgets(
      'displays English login form with LTR direction',
      (tester) async {
        await pumpLogin(
          tester,
          locale: const Locale('en'),
        );

        expect(
          find.text('Username'),
          findsOneWidget,
        );

        expect(
          find.text('Password'),
          findsOneWidget,
        );

        expect(
          find.text('Login'),
          findsOneWidget,
        );

        expect(
          Directionality.of(
            tester.element(find.byType(LoginForm)),
          ),
          TextDirection.ltr,
        );
      },
    );
  });

  group('LoginForm - Validation', () {
    // 3. Empty credentials.

    testWidgets(
      'shows validation errors for empty fields',
      (tester) async {
        await pumpLogin(tester);

        final l10n = localizations(tester);

        await submitLogin(tester);

        expect(
          find.text(l10n.usernameRequired),
          findsOneWidget,
        );

        expect(
          find.text(l10n.passwordRequired),
          findsOneWidget,
        );

        verifyZeroInteractions(repository);
      },
    );

    // 4. Whitespace username.

    testWidgets(
      'rejects username containing only whitespace',
      (tester) async {
        await pumpLogin(tester);

        final l10n = localizations(tester);

        await enterCredentials(
          tester,
          username: '   ',
        );

        await submitLogin(tester);

        expect(
          find.text(l10n.usernameRequired),
          findsOneWidget,
        );

        verifyZeroInteractions(repository);
      },
    );

    // 5. Empty password.

    testWidgets(
      'rejects empty password',
      (tester) async {
        await pumpLogin(tester);

        final l10n = localizations(tester);

        await enterCredentials(
          tester,
          password: '',
        );

        await submitLogin(tester);

        expect(
          find.text(l10n.passwordRequired),
          findsOneWidget,
        );

        verifyZeroInteractions(repository);
      },
    );
  });

  group('LoginForm - Password visibility', () {
    // 6. Show and hide password.

    testWidgets(
      'toggles password visibility',
      (tester) async {
        await pumpLogin(tester);

        final l10n = localizations(tester);

        expect(
          tester.widget<TextField>(
            passwordField,
          ).obscureText,
          isTrue,
        );

        await tester.tap(
          find.byTooltip(l10n.showPassword),
        );

        await tester.pump();

        expect(
          tester.widget<TextField>(
            passwordField,
          ).obscureText,
          isFalse,
        );

        await tester.tap(
          find.byTooltip(l10n.hidePassword),
        );

        await tester.pump();

        expect(
          tester.widget<TextField>(
            passwordField,
          ).obscureText,
          isTrue,
        );
      },
    );
  });

  group('LoginForm - Submission', () {
    // 7. Submit valid credentials.

    testWidgets(
      'submits trimmed username and unchanged password',
      (tester) async {
        when(
          () => repository.login(
            username: 'testuser',
            password: ' password123 ',
          ),
        ).thenAnswer((_) async => user);

        await pumpLogin(tester);

        await enterCredentials(
          tester,
          username: '  testuser  ',
          password: ' password123 ',
        );

        await submitLogin(tester);

        await tester.pump();

        expect(
          cubit.state,
          const AuthAuthenticated(user: user),
        );

        verify(
          () => repository.login(
            username: 'testuser',
            password: ' password123 ',
          ),
        ).called(1);
      },
    );

    // 8. Submit through keyboard action.

    testWidgets(
      'submits login using keyboard done action',
      (tester) async {
        when(
          () => repository.login(
            username: 'testuser',
            password: 'password123',
          ),
        ).thenAnswer((_) async => user);

        await pumpLogin(tester);

        await enterCredentials(tester);

        await tester.testTextInput.receiveAction(
          TextInputAction.done,
        );

        await tester.pump();

        expect(
          cubit.state,
          const AuthAuthenticated(user: user),
        );

        verify(
          () => repository.login(
            username: 'testuser',
            password: 'password123',
          ),
        ).called(1);
      },
    );

    // 9. Disable form during login.

    testWidgets(
      'disables inputs and button while logging in',
      (tester) async {
        final completer = Completer<AuthUserModel>();

        when(
          () => repository.login(
            username: 'testuser',
            password: 'password123',
          ),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpLogin(tester);

        final l10n = localizations(tester);

        await enterCredentials(tester);

        await submitLogin(tester);

        expect(
          cubit.state,
          const AuthLoading(),
        );

        expect(
          tester.widget<FilledButton>(
            loginButton,
          ).onPressed,
          isNull,
        );

        expect(
          tester.widget<TextField>(
            usernameField,
          ).enabled,
          isFalse,
        );

        expect(
          tester.widget<TextField>(
            passwordField,
          ).enabled,
          isFalse,
        );

        // Verify that password visibility is disabled.

        expect(
          tester.widget<IconButton>(
            find.widgetWithIcon(
              IconButton,
              Icons.visibility_outlined,
            ),
          ).onPressed,
          isNull,
        );

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
        );

        expect(
          find.text(l10n.loggingIn),
          findsOneWidget,
        );

        completer.complete(user);

        await tester.pump();
        await tester.pump();

        expect(
          cubit.state,
          const AuthAuthenticated(user: user),
        );
      },
    );

    // 10. Disable form during session check.

    testWidgets(
      'disables login form while checking session',
      (tester) async {
        final completer = Completer<AuthUserModel?>();

        when(
          () => repository.restoreSession(),
        ).thenAnswer(
          (_) => completer.future,
        );

        await pumpLogin(tester);

        final request = cubit.restoreSession();

        await tester.pump();
        await tester.pumpAndSettle();

        expect(
          cubit.state,
          const AuthCheckingSession(),
        );

        expect(
          tester.widget<FilledButton>(
            loginButton,
          ).onPressed,
          isNull,
        );

        expect(
          tester.widget<TextField>(
            usernameField,
          ).enabled,
          isFalse,
        );

        expect(
          tester.widget<TextField>(
            passwordField,
          ).enabled,
          isFalse,
        );

        // Complete session restoration.

        completer.complete(null);

        await tester.pump();

        await request;

        await tester.pumpAndSettle();

        expect(
          cubit.state,
          const AuthUnauthenticated(),
        );

        // Verify that inputs become enabled again.

        expect(
          tester.widget<FilledButton>(
            loginButton,
          ).onPressed,
          isNotNull,
        );

        expect(
          tester.widget<TextField>(
            usernameField,
          ).enabled,
          isTrue,
        );

        expect(
          tester.widget<TextField>(
            passwordField,
          ).enabled,
          isTrue,
        );
      },
    );
  });

  group('LoginScreen - Feedback messages', () {
    // 11. Display invalid credentials message.

    testWidgets(
      'displays login failure message',
      (tester) async {
        when(
          () => repository.login(
            username: 'testuser',
            password: 'wrongpassword',
          ),
        ).thenThrow(
          const ApiException(
            type: ApiErrorType.unauthorized,
          ),
        );

        await pumpLogin(tester);

        final l10n = localizations(tester);

        await enterCredentials(
          tester,
          password: 'wrongpassword',
        );

        await submitLogin(tester);

        await tester.pump(
          const Duration(milliseconds: 350),
        );

        expect(
          find.byType(SnackBar),
          findsOneWidget,
        );

        expect(
          find.text(l10n.invalidCredentials),
          findsOneWidget,
        );

        expect(
          cubit.state,
          const AuthFailure(
            errorType: ApiErrorType.unauthorized,
          ),
        );
      },
    );

    // 12. Display successful login message.

    testWidgets(
      'displays successful login message',
      (tester) async {
        when(
          () => repository.login(
            username: 'testuser',
            password: 'password123',
          ),
        ).thenAnswer((_) async => user);

        await pumpLogin(tester);

        final l10n = localizations(tester);

        await enterCredentials(tester);

        await submitLogin(tester);

        await tester.pump(
          const Duration(milliseconds: 350),
        );

        expect(
          find.byType(SnackBar),
          findsOneWidget,
        );

        expect(
          find.text(l10n.loginSuccess),
          findsOneWidget,
        );
      },
    );

    // 13. Display expired session message.

    testWidgets(
      'displays expired session message',
      (tester) async {
        await pumpLogin(tester);

        final l10n = localizations(tester);

        cubit.sessionExpired();

        await tester.pump();

        await tester.pump(
          const Duration(milliseconds: 350),
        );

        expect(
          find.byType(SnackBar),
          findsOneWidget,
        );

        expect(
          find.text(l10n.sessionExpired),
          findsOneWidget,
        );

        expect(
          cubit.state,
          const AuthSessionExpired(),
        );
      },
    );
  });
}