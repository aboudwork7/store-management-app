import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:store/core/network/api_endpoints.dart';
import 'package:store/core/network/interceptors/auth_interceptor.dart';
import 'package:store/core/storage/secure_storage_service.dart';

class MockTokenStorage extends Mock
    implements TokenStorage {}

class TestHttpClientAdapter implements HttpClientAdapter {
  final FutureOr<ResponseBody> Function(
    RequestOptions options,
  ) respond;

  TestHttpClientAdapter(this.respond);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(
  int statusCode, [
  Map<String, dynamic> data = const {},
]) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [
        Headers.jsonContentType,
      ],
    },
  );
}

void main() {
  late Dio dio;
  late MockTokenStorage storage;
  late StoredSession? currentSession;

  late List<RequestOptions> mainRequests;
  late List<RequestOptions> refreshRequests;

  late FutureOr<ResponseBody> Function(
    RequestOptions,
  ) onMain;

  late FutureOr<ResponseBody> Function(
    RequestOptions,
  ) onRefresh;

  late int expiredCount;

  const oldTokens = AuthTokens(
    accessToken: 'old_access_token',
    refreshToken: 'old_refresh_token',
  );

  const oldSession = StoredSession(
    generation: 1,
    revision: 0,
    tokens: oldTokens,
  );

  const replacementSession = StoredSession(
    generation: 2,
    revision: 0,
    tokens: AuthTokens(
      accessToken: 'replacement_access_token',
      refreshToken: 'replacement_refresh_token',
    ),
  );

  Matcher statusError(int statusCode) {
    return isA<DioException>().having(
      (error) => error.response?.statusCode,
      'statusCode',
      statusCode,
    );
  }

  setUpAll(() {
    registerFallbackValue(oldTokens);
    registerFallbackValue(oldSession);
  });

  setUp(() {
    storage = MockTokenStorage();

    currentSession = oldSession;

    expiredCount = 0;

    mainRequests = [];
    refreshRequests = [];

    when(
      () => storage.readSession(),
    ).thenAnswer(
      (_) async => currentSession,
    );

    // Simulate updating tokens only if the
    // stored session is still current.

    when(
      () => storage.updateTokens(
        any(),
        any(),
      ),
    ).thenAnswer((invocation) async {
      final expectedSession =
          invocation.positionalArguments[0]
              as StoredSession;

      final tokens =
          invocation.positionalArguments[1]
              as AuthTokens;

      final current = currentSession;

      if (current == null ||
          current.generation != expectedSession.generation ||
          current.revision != expectedSession.revision) {
        return false;
      }

      currentSession = StoredSession(
        generation: current.generation,
        revision: current.revision + 1,
        tokens: tokens,
      );

      return true;
    });

    // Simulate clearing only the current session.

    when(
      () => storage.clearIfCurrent(any()),
    ).thenAnswer((invocation) async {
      final expectedSession =
          invocation.positionalArguments[0]
              as StoredSession;

      final current = currentSession;

      if (current == null ||
          current.generation != expectedSession.generation ||
          current.revision != expectedSession.revision) {
        return false;
      }

      currentSession = null;

      return true;
    });

    onMain = (_) => jsonResponse(
      200,
      {'success': true},
    );

    onRefresh = (_) => jsonResponse(
      200,
      {
        'accessToken': 'new_access_token',
        'refreshToken': 'new_refresh_token',
      },
    );

    dio = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.baseUrl,
        followRedirects: true,
      ),
    );

    dio.httpClientAdapter = TestHttpClientAdapter(
      (options) {
        mainRequests.add(options);

        return onMain(options);
      },
    );

    dio.interceptors.add(
      AuthInterceptor(
        tokenStorage: storage,
        dio: dio,

        onSessionExpired: () {
          expiredCount++;
        },

        refreshHttpClientAdapter:
            TestHttpClientAdapter(
          (options) {
            refreshRequests.add(options);

            return onRefresh(options);
          },
        ),
      ),
    );
  });

  tearDown(() {
    dio.close(force: true);
  });

  group('AuthInterceptor - Request handling', () {
    // 1. Attach access token.

    test('attaches token to trusted API requests', () async {
      await dio.get<dynamic>(
        ApiEndpoints.products,
      );

      final request = mainRequests.single;

      expect(
        request.headers['Authorization'],
        'Bearer old_access_token',
      );

      expect(request.followRedirects, isFalse);

      expect(
        request.extra['auth_generation'],
        1,
      );

      expect(
        request.extra['auth_revision'],
        0,
      );
    });

    // 2. No stored session.

    test('sends request without token when session is missing', () async {
      currentSession = null;

      await dio.get<dynamic>(
        ApiEndpoints.products,
      );

      expect(
        mainRequests.single.headers['Authorization'],
        isNull,
      );

      expect(refreshRequests, isEmpty);
    });

    // 3-4. Excluded authentication endpoints.

    for (final endpoint in [
      ApiEndpoints.login,
      ApiEndpoints.refreshToken,
    ]) {
      test(
        'does not attach token to $endpoint',
        () async {
          onMain = (_) => jsonResponse(401);

          await expectLater(
            dio.post<dynamic>(endpoint),
            throwsA(statusError(401)),
          );

          expect(
            mainRequests.single.headers['Authorization'],
            isNull,
          );

          expect(refreshRequests, isEmpty);

          verifyNever(
            () => storage.readSession(),
          );
        },
      );
    }

    // 5. Untrusted destinations.

    test('does not attach tokens to untrusted destinations', () async {
      final urls = [
        'https://example.invalid/products',
        'http://dummyjson.com/products',
        'https://dummyjson.com:444/products',
      ];

      for (final url in urls) {
        await dio.get<dynamic>(url);
      }

      expect(mainRequests, hasLength(3));

      for (final request in mainRequests) {
        expect(
          request.headers['Authorization'],
          isNull,
        );
      }

      verifyNever(
        () => storage.readSession(),
      );

      expect(refreshRequests, isEmpty);
    });

    // 6. Storage reading failure.

    test('rejects request when secure storage read fails', () async {
      when(
        () => storage.readSession(),
      ).thenThrow(
        StateError('Storage read failed'),
      );

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        throwsA(
          isA<DioException>().having(
            (error) => error.type,
            'type',
            DioExceptionType.unknown,
          ),
        ),
      );

      expect(mainRequests, isEmpty);
      expect(refreshRequests, isEmpty);
    });
  });

  group('AuthInterceptor - Error handling', () {
    // 7. Ignore errors other than 401.

    test('does not refresh tokens for server errors', () async {
      onMain = (_) => jsonResponse(500);

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        throwsA(statusError(500)),
      );

      expect(refreshRequests, isEmpty);
      expect(expiredCount, 0);
      expect(currentSession, oldSession);
    });

    // 8. Unauthorized request without session.

    test('does not refresh when no session exists', () async {
      currentSession = null;

      onMain = (_) => jsonResponse(401);

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        throwsA(statusError(401)),
      );

      expect(refreshRequests, isEmpty);
      expect(expiredCount, 0);
    });
  });

  group('AuthInterceptor - Token refresh', () {
    // 9. Refresh and retry successfully.

    test('refreshes tokens and retries failed request', () async {
      final authorizationHeaders = <Object?>[];

      onMain = (options) {
        final authorization =
            options.headers['Authorization'];

        authorizationHeaders.add(authorization);

        if (authorization == 'Bearer old_access_token') {
          return jsonResponse(401);
        }

        return jsonResponse(
          200,
          {'success': true},
        );
      };

      final response = await dio.get<dynamic>(
        ApiEndpoints.products,
      );

      expect(response.statusCode, 200);

      expect(
        authorizationHeaders,
        [
          'Bearer old_access_token',
          'Bearer new_access_token',
        ],
      );

      expect(mainRequests, hasLength(2));
      expect(refreshRequests, hasLength(1));

      expect(
        refreshRequests.single.path,
        ApiEndpoints.refreshToken,
      );

      expect(
        refreshRequests.single.data,
        {
          'refreshToken': 'old_refresh_token',
        },
      );

      expect(
        currentSession?.tokens.accessToken,
        'new_access_token',
      );

      expect(
        currentSession?.tokens.refreshToken,
        'new_refresh_token',
      );

      expect(currentSession?.revision, 1);
      expect(expiredCount, 0);

      verify(
        () => storage.updateTokens(
          any(),
          any(),
        ),
      ).called(1);
    });

    // 10. Invalid refresh response.

    test('expires session when refresh response is invalid', () async {
      onMain = (_) => jsonResponse(401);

      onRefresh = (_) => jsonResponse(
        200,
        {'accessToken': ''},
      );

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        throwsA(statusError(401)),
      );

      expect(refreshRequests, hasLength(1));
      expect(currentSession, isNull);
      expect(expiredCount, 1);
      expect(mainRequests, hasLength(1));
    });

    // 11. Refresh token rejected.

    test('expires session when refresh token is rejected', () async {
      onMain = (_) => jsonResponse(401);

      onRefresh = (_) => jsonResponse(401);

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        throwsA(statusError(401)),
      );

      expect(refreshRequests, hasLength(1));
      expect(currentSession, isNull);
      expect(expiredCount, 1);

      verify(
        () => storage.clearIfCurrent(any()),
      ).called(1);
    });

    // 12. Prevent infinite retry loop.

    test('does not refresh repeatedly when retried request fails', () async {
      onMain = (_) => jsonResponse(401);

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        throwsA(statusError(401)),
      );

      expect(mainRequests, hasLength(2));
      expect(refreshRequests, hasLength(1));
      expect(currentSession, isNull);
      expect(expiredCount, 1);
    });

    // 13. Concurrent refresh requests.

    test('shares one refresh for concurrent unauthorized requests', () async {
      final bothRequestsStarted = Completer<void>();

      var oldTokenRequests = 0;

      onMain = (options) {
        if (options.headers['Authorization'] ==
            'Bearer old_access_token') {
          oldTokenRequests++;

          if (oldTokenRequests == 2 &&
              !bothRequestsStarted.isCompleted) {
            bothRequestsStarted.complete();
          }

          return jsonResponse(401);
        }

        return jsonResponse(200);
      };

      onRefresh = (_) async {
        await bothRequestsStarted.future;

        return jsonResponse(
          200,
          {
            'accessToken': 'new_access_token',
            'refreshToken': 'new_refresh_token',
          },
        );
      };

      final responses = await Future.wait([
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        dio.get<dynamic>(
          ApiEndpoints.users,
        ),
      ]);

      expect(
        responses.map(
          (response) => response.statusCode,
        ),
        [200, 200],
      );

      expect(oldTokenRequests, 2);
      expect(mainRequests, hasLength(4));
      expect(refreshRequests, hasLength(1));
      expect(currentSession?.revision, 1);
      expect(expiredCount, 0);
    });

    // 14. Protect replacement session.

    test('ignores refresh results belonging to an old session', () async {
      onMain = (_) => jsonResponse(401);

      onRefresh = (_) {
        // Simulate a new login during token refresh.

        currentSession = replacementSession;

        return jsonResponse(
          200,
          {
            'accessToken': 'stale_access_token',
            'refreshToken': 'stale_refresh_token',
          },
        );
      };

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.products,
        ),
        throwsA(statusError(401)),
      );

      expect(
        currentSession,
        replacementSession,
      );

      expect(
        currentSession?.tokens.accessToken,
        'replacement_access_token',
      );

      expect(mainRequests, hasLength(1));
      expect(refreshRequests, hasLength(1));
      expect(expiredCount, 0);

      verifyNever(
        () => storage.clearIfCurrent(any()),
      );
    });

    // 15. Non-replayable request body.

    test('does not retry FormData requests after refresh', () async {
      onMain = (_) => jsonResponse(401);

      final formData = FormData.fromMap({
        'name': 'Test product',
      });

      await expectLater(
        dio.post<dynamic>(
          ApiEndpoints.addProduct,
          data: formData,
        ),
        throwsA(statusError(401)),
      );

      expect(mainRequests, hasLength(1));
      expect(refreshRequests, hasLength(1));

      expect(
        currentSession?.tokens.accessToken,
        'new_access_token',
      );

      expect(expiredCount, 0);
    });
  });
}