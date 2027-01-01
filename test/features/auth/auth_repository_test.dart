import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/errors/exceptions.dart';

import 'package:store/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:store/features/auth/data/datasources/auth_remote_datasource.dart';

import 'package:store/features/auth/data/models/auth_user_model.dart';
import 'package:store/features/auth/data/models/login_response_model.dart';
import 'package:store/features/auth/data/models/token_model.dart';

import 'package:store/features/auth/data/repositories/auth_repository.dart';

class MockAuthRemoteDataSource extends Mock
    implements AuthRemoteDataSource {}

class MockAuthLocalDataSource extends Mock
    implements AuthLocalDataSource {}

void main() {
  late MockAuthRemoteDataSource remoteDataSource;
  late MockAuthLocalDataSource localDataSource;
  late AuthRepository repository;

  const user = AuthUserModel(
    id: 1,
    username: 'testuser',
    firstName: 'Test',
    lastName: 'User',
    email: 'test@example.com',
  );

  const tokens = TokenModel(
    accessToken: 'test_access_token',
    refreshToken: 'test_refresh_token',
  );

  const loginResponse = LoginResponseModel(
    user: user,
    tokens: tokens,
  );

  setUp(() {
    remoteDataSource = MockAuthRemoteDataSource();

    localDataSource = MockAuthLocalDataSource();

    repository = AuthRepository(
      remoteDataSource: remoteDataSource,
      localDataSource: localDataSource,
    );
  });

  group('AuthRepository - Login', () {
    // 1. Successful login and token storage.

    test('login returns user and saves tokens', () async {
      when(
        () => remoteDataSource.login(
          username: 'testuser',
          password: 'password123',
        ),
      ).thenAnswer((_) async => loginResponse);

      when(
        () => localDataSource.saveTokens(tokens),
      ).thenAnswer((_) async {});

      final result = await repository.login(
        username: 'testuser',
        password: 'password123',
      );

      expect(result, user);

      verifyInOrder([
        () => remoteDataSource.login(
          username: 'testuser',
          password: 'password123',
        ),
        () => localDataSource.saveTokens(tokens),
      ]);
    });

    // 2. Invalid login credentials.

    test('login failure does not save tokens', () async {
      when(
        () => remoteDataSource.login(
          username: 'testuser',
          password: 'wrongpassword',
        ),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.unauthorized,
        ),
      );

      await expectLater(
        repository.login(
          username: 'testuser',
          password: 'wrongpassword',
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.unauthorized,
          ),
        ),
      );

      verifyZeroInteractions(localDataSource);
    });

    // 3. Failed token storage.

    test('login propagates token storage failure', () async {
      when(
        () => remoteDataSource.login(
          username: 'testuser',
          password: 'password123',
        ),
      ).thenAnswer((_) async => loginResponse);

      when(
        () => localDataSource.saveTokens(tokens),
      ).thenThrow(
        StateError('Token storage failed'),
      );

      await expectLater(
        repository.login(
          username: 'testuser',
          password: 'password123',
        ),
        throwsA(isA<StateError>()),
      );

      verify(
        () => localDataSource.saveTokens(tokens),
      ).called(1);
    });
  });

  group('AuthRepository - Restore session', () {
    // 4. No stored session.

    test('returns null when session does not exist', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenAnswer((_) async => false);

      final result = await repository.restoreSession();

      expect(result, isNull);

      verify(
        () => localDataSource.hasSession(),
      ).called(1);

      verifyZeroInteractions(remoteDataSource);
    });

    // 5. Restore valid session.

    test('restores user when session is valid', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenAnswer((_) async => true);

      when(
        () => remoteDataSource.getCurrentUser(),
      ).thenAnswer((_) async => user);

      final result = await repository.restoreSession();

      expect(result, user);

      verifyInOrder([
        () => localDataSource.hasSession(),
        () => remoteDataSource.getCurrentUser(),
      ]);
    });

    // 6. Expired or unauthorized session.

    test('returns null when session is unauthorized', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenAnswer((_) async => true);

      when(
        () => remoteDataSource.getCurrentUser(),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.unauthorized,
        ),
      );

      final result = await repository.restoreSession();

      expect(result, isNull);
    });

    // 7. Connection failure.

    test('propagates connection errors', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenAnswer((_) async => true);

      when(
        () => remoteDataSource.getCurrentUser(),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.connection,
        ),
      );

      await expectLater(
        repository.restoreSession(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.connection,
          ),
        ),
      );

      verifyNever(
        () => localDataSource.clearSession(),
      );
    });

    // 8. Server failure.

    test('propagates server errors', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenAnswer((_) async => true);

      when(
        () => remoteDataSource.getCurrentUser(),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.server,
        ),
      );

      await expectLater(
        repository.restoreSession(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.server,
          ),
        ),
      );

      verifyNever(
        () => localDataSource.clearSession(),
      );
    });

    // 9. Local storage failure.

    test('propagates session storage errors', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenThrow(
        StateError('Unable to read session'),
      );

      await expectLater(
        repository.restoreSession(),
        throwsA(isA<StateError>()),
      );

      verifyZeroInteractions(remoteDataSource);
    });
  });

  group('AuthRepository - Current user', () {
    // 10. Retrieve current user.

    test('getCurrentUser returns authenticated user', () async {
      when(
        () => remoteDataSource.getCurrentUser(),
      ).thenAnswer((_) async => user);

      final result = await repository.getCurrentUser();

      expect(result, user);

      verify(
        () => remoteDataSource.getCurrentUser(),
      ).called(1);
    });

    // 11. Current user request failure.

    test('getCurrentUser propagates API errors', () async {
      when(
        () => remoteDataSource.getCurrentUser(),
      ).thenThrow(
        const ApiException(
          type: ApiErrorType.timeout,
        ),
      );

      await expectLater(
        repository.getCurrentUser(),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiErrorType.timeout,
          ),
        ),
      );
    });
  });

  group('AuthRepository - Logout', () {
    // 12. Successful logout.

    test('logout clears stored session', () async {
      when(
        () => localDataSource.clearSession(),
      ).thenAnswer((_) async {});

      await repository.logout();

      verify(
        () => localDataSource.clearSession(),
      ).called(1);

      verifyZeroInteractions(remoteDataSource);
    });

    // 13. Logout failure.

    test('logout propagates storage failure', () async {
      when(
        () => localDataSource.clearSession(),
      ).thenThrow(
        StateError('Unable to clear session'),
      );

      await expectLater(
        repository.logout(),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('AuthRepository - Check session', () {
    // 14. Existing session.

    test('hasSession returns true when session exists', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenAnswer((_) async => true);

      expect(
        await repository.hasSession(),
        isTrue,
      );

      verify(
        () => localDataSource.hasSession(),
      ).called(1);
    });

    // 15. Missing session.

    test('hasSession returns false when session is missing', () async {
      when(
        () => localDataSource.hasSession(),
      ).thenAnswer((_) async => false);

      expect(
        await repository.hasSession(),
        isFalse,
      );

      verify(
        () => localDataSource.hasSession(),
      ).called(1);
    });
  });
}