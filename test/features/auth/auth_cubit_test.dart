import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/auth/data/models/auth_user_model.dart';
import 'package:store/features/auth/data/repositories/auth_repository.dart';

import 'package:store/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:store/features/auth/presentation/cubit/auth_state.dart';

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

  setUp(() {
    repository = MockAuthRepository();

    cubit = AuthCubit(
      authRepository: repository,
    );
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  group('AuthCubit', () {
    // 1. Initial state

    test('initial state is AuthInitial', () {
      expect(
        cubit.state,
        const AuthInitial(),
      );
    });

    // 2. Successful login

    test('login succeeds with valid credentials', () async {
      when(
        () => repository.login(
          username: 'testuser',
          password: 'password123',
        ),
      ).thenAnswer((_) async => user);

      final expectation = expectLater(
        cubit.stream,
        emitsInOrder([
          const AuthLoading(),
          const AuthAuthenticated(user: user),
        ]),
      );

      await cubit.login(
        username: 'testuser',
        password: 'password123',
      );

      await expectation;

      verify(
        () => repository.login(
          username: 'testuser',
          password: 'password123',
        ),
      ).called(1);
    });

    // 3. Username normalization

    test('login trims username but preserves password', () async {
      when(
        () => repository.login(
          username: 'testuser',
          password: ' password123 ',
        ),
      ).thenAnswer((_) async => user);

      await cubit.login(
        username: '  testuser  ',
        password: ' password123 ',
      );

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
    });

    // 4. Empty username

    test('login fails when username is empty', () async {
      await cubit.login(
        username: '   ',
        password: 'password123',
      );

      expect(
        cubit.state,
        const AuthFailure(
          errorType: ApiErrorType.validation,
        ),
      );

      verifyZeroInteractions(repository);
    });

    // 5. Empty password

    test('login fails when password is empty', () async {
      await cubit.login(
        username: 'testuser',
        password: '',
      );

      expect(
        cubit.state,
        const AuthFailure(
          errorType: ApiErrorType.validation,
        ),
      );

      verifyZeroInteractions(repository);
    });

    // 6. Invalid credentials

    test('login handles unauthorized error', () async {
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

      await cubit.login(
        username: 'testuser',
        password: 'wrongpassword',
      );

      expect(
        cubit.state,
        const AuthFailure(
          errorType: ApiErrorType.unauthorized,
        ),
      );
    });

    // 7. Unexpected login error

    test('login handles unexpected errors', () async {
      when(
        () => repository.login(
          username: 'testuser',
          password: 'password123',
        ),
      ).thenThrow(
        StateError('Unexpected error'),
      );

      await cubit.login(
        username: 'testuser',
        password: 'password123',
      );

      expect(
        cubit.state,
        const AuthFailure(
          errorType: ApiErrorType.unknown,
        ),
      );
    });

    // 8. Restore existing session

    test('restoreSession restores authenticated user', () async {
      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) async => user);

      final expectation = expectLater(
        cubit.stream,
        emitsInOrder([
          const AuthCheckingSession(),
          const AuthAuthenticated(user: user),
        ]),
      );

      await cubit.restoreSession();

      await expectation;

      verify(
        () => repository.restoreSession(),
      ).called(1);
    });

    // 9. No stored session

    test('restoreSession handles missing session', () async {
      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) async => null);

      await cubit.restoreSession();

      expect(
        cubit.state,
        const AuthUnauthenticated(),
      );
    });

    // 10. Session restoration failure

    test('restoreSession handles connection errors', () async {
      when(
        () => repository.restoreSession(),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.connection,
        ),
      );

      await cubit.restoreSession();

      expect(
        cubit.state,
        const AuthSessionFailure(
          errorType: ApiErrorType.connection,
        ),
      );
    });

    // 11. Successful logout

    test('logout clears authenticated state', () async {
      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) async => user);

      when(
        () => repository.logout(),
      ).thenAnswer((_) async {});

      await cubit.restoreSession();

      expect(
        cubit.state,
        const AuthAuthenticated(user: user),
      );

      await cubit.logout();

      expect(
        cubit.state,
        const AuthUnauthenticated(),
      );

      verify(
        () => repository.logout(),
      ).called(1);
    });

    // 12. Logout failure

    test('logout handles repository failure', () async {
      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) async => user);

      when(
        () => repository.logout(),
      ).thenThrow(
        StateError('Logout failed'),
      );

      await cubit.restoreSession();

      await cubit.logout();

      expect(
        cubit.state,
        const AuthSessionFailure(
          errorType: ApiErrorType.unknown,
        ),
      );
    });

    // 13. Prevent duplicate login requests

    test('prevents duplicate login requests', () async {
      final completer = Completer<AuthUserModel>();

      when(
        () => repository.login(
          username: 'testuser',
          password: 'password123',
        ),
      ).thenAnswer((_) => completer.future);

      final firstRequest = cubit.login(
        username: 'testuser',
        password: 'password123',
      );

      expect(
        cubit.state,
        const AuthLoading(),
      );

      await cubit.login(
        username: 'testuser',
        password: 'password123',
      );

      completer.complete(user);

      await firstRequest;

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
    });

    // 14. Session expiration

    test('sessionExpired changes authenticated state', () async {
      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) async => user);

      await cubit.restoreSession();

      cubit.sessionExpired();

      expect(
        cubit.state,
        const AuthSessionExpired(),
      );
    });

    // 15. Ignore stale login results

    test('ignores login result after session expiration', () async {
      final completer = Completer<AuthUserModel>();

      when(
        () => repository.login(
          username: 'testuser',
          password: 'password123',
        ),
      ).thenAnswer((_) => completer.future);

      final request = cubit.login(
        username: 'testuser',
        password: 'password123',
      );

      cubit.sessionExpired();

      completer.complete(user);

      await request;

      expect(
        cubit.state,
        const AuthSessionExpired(),
      );
    });

    // 16. Ignore pending results after closing Cubit

    test('ignores pending results after close', () async {
      final completer = Completer<AuthUserModel?>();

      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) => completer.future);

      final request = cubit.restoreSession();

      await cubit.close();

      completer.complete(user);

      await request;

      expect(cubit.isClosed, isTrue);

      expect(
        cubit.state,
        const AuthCheckingSession(),
      );
    });
  });
}