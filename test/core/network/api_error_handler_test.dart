import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:store/core/errors/exceptions.dart';
import 'package:store/core/network/api_error_handler.dart';

void main() {
  DioException createConnectionError() {
    return DioException(
      requestOptions: RequestOptions(
        path: '/test',
      ),
      type: DioExceptionType.connectionError,
    );
  }

  DioException createResponseError(
    int statusCode,
  ) {
    final request = RequestOptions(
      path: '/test',
    );

    return DioException(
      requestOptions: request,
      type: DioExceptionType.badResponse,
      response: Response<dynamic>(
        requestOptions: request,
        statusCode: statusCode,
      ),
    );
  }

  Matcher apiError(ApiErrorType type) {
    return isA<ApiException>().having(
      (error) => error.type,
      'type',
      type,
    );
  }

  group('ApiErrorHandler - Handle errors', () {
    // 1. Preserve existing ApiException.

    test('returns existing ApiException unchanged', () {
      const original = ApiException(
        type: ApiErrorType.unauthorized,
        statusCode: 401,
      );

      final result = ApiErrorHandler.handle(
        original,
      );

      expect(result, same(original));
      expect(result.statusCode, 401);
    });

    // 2. Convert DioException.

    test('converts DioException to ApiException', () {
      final result = ApiErrorHandler.handle(
        createConnectionError(),
      );

      expect(
        result.type,
        ApiErrorType.connection,
      );
    });

    // 3. Convert format errors.

    test('maps FormatException to unknown', () {
      final result = ApiErrorHandler.handle(
        const FormatException(
          'Invalid JSON response',
        ),
      );

      expect(
        result.type,
        ApiErrorType.unknown,
      );
    });

    // 4. Convert unexpected errors.

    test('maps unexpected errors to unknown', () {
      final result = ApiErrorHandler.handle(
        StateError('Unexpected failure'),
      );

      expect(
        result.type,
        ApiErrorType.unknown,
      );
    });
  });

  group('ApiErrorHandler - Execute operations', () {
    // 5. Successful operation.

    test('returns successful operation result', () async {
      final result = await ApiErrorHandler.execute<int>(
        () async => 42,
      );

      expect(result, 42);
    });

    // 6. Void operation.

    test('supports successful void operations', () async {
      var completed = false;

      await ApiErrorHandler.execute<void>(
        () async {
          completed = true;
        },
      );

      expect(completed, isTrue);
    });

    // 7. Convert asynchronous DioException.

    test('converts async DioException with status code', () async {
      await expectLater(
        ApiErrorHandler.execute<void>(
          () async {
            throw createResponseError(401);
          },
        ),
        throwsA(
          isA<ApiException>()
              .having(
                (error) => error.type,
                'type',
                ApiErrorType.unauthorized,
              )
              .having(
                (error) => error.statusCode,
                'statusCode',
                401,
              ),
        ),
      );
    });

    // 8. Convert asynchronous FormatException.

    test('converts FormatException during execution', () async {
      await expectLater(
        ApiErrorHandler.execute<void>(
          () async {
            throw const FormatException(
              'Invalid data',
            );
          },
        ),
        throwsA(
          apiError(ApiErrorType.unknown),
        ),
      );
    });

    // 9. Preserve existing ApiException.

    test('propagates existing ApiException unchanged', () async {
      const original = ApiException(
        type: ApiErrorType.forbidden,
        statusCode: 403,
      );

      await expectLater(
        ApiErrorHandler.execute<void>(
          () async {
            throw original;
          },
        ),
        throwsA(same(original)),
      );
    });

    // 10. Preserve unexpected programming errors.

    test('propagates unexpected programming errors unchanged', () async {
      final original = StateError(
        'Unexpected failure',
      );

      await expectLater(
        ApiErrorHandler.execute<void>(
          () async {
            throw original;
          },
        ),
        throwsA(same(original)),
      );
    });

    // 11. Handle synchronous DioException.

    test('converts synchronous DioException', () async {
      await expectLater(
        ApiErrorHandler.execute<void>(
          () {
            throw createConnectionError();
          },
        ),
        throwsA(
          apiError(ApiErrorType.connection),
        ),
      );
    });

    // 12. Preserve original stack trace.

    test('preserves stack trace when converting error', () async {
      final originalStack = StackTrace.fromString(
        'original_stack_trace_marker',
      );

      try {
        await ApiErrorHandler.execute<void>(
          () async {
            Error.throwWithStackTrace(
              createConnectionError(),
              originalStack,
            );
          },
        );

        fail('Expected ApiException');
      } on ApiException catch (error, stackTrace) {
        expect(
          error.type,
          ApiErrorType.connection,
        );

        expect(
          stackTrace.toString(),
          contains('original_stack_trace_marker'),
        );
      }
    });
  });
}