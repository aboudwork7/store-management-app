import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:store/core/errors/exceptions.dart';

void main() {
  DioException createDioError(
    DioExceptionType type, {
    int? statusCode,
  }) {
    final request = RequestOptions(
      path: '/test',
    );

    return DioException(
      requestOptions: request,
      type: type,
      response: statusCode == null
          ? null
          : Response<dynamic>(
              requestOptions: request,
              statusCode: statusCode,
            ),
    );
  }

  group('ApiException - Timeout errors', () {
    // 1-4. All timeout types.

    final timeoutTypes = [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.transformTimeout,
    ];

    for (final type in timeoutTypes) {
      test('maps ${type.name} to timeout', () {
        final result = ApiException.fromDioException(
          createDioError(type),
        );

        expect(
          result.type,
          ApiErrorType.timeout,
        );

        expect(result.statusCode, isNull);
      });
    }
  });

  group('ApiException - Network errors', () {
    // 5-8. Network error mappings.

    final errorMappings = {
      DioExceptionType.connectionError:
          ApiErrorType.connection,

      DioExceptionType.badCertificate:
          ApiErrorType.badCertificate,

      DioExceptionType.cancel:
          ApiErrorType.cancelled,

      DioExceptionType.unknown:
          ApiErrorType.unknown,
    };

    for (final entry in errorMappings.entries) {
      test('maps ${entry.key.name} to ${entry.value.name}', () {
        final result = ApiException.fromDioException(
          createDioError(entry.key),
        );

        expect(result.type, entry.value);
        expect(result.statusCode, isNull);
      });
    }
  });

  group('ApiException - HTTP status codes', () {
    // 9-22. HTTP error mappings.

    final statusMappings = {
      400: ApiErrorType.validation,
      422: ApiErrorType.validation,
      401: ApiErrorType.unauthorized,
      403: ApiErrorType.forbidden,
      404: ApiErrorType.notFound,
      429: ApiErrorType.rateLimited,

      500: ApiErrorType.server,
      502: ApiErrorType.server,
      503: ApiErrorType.server,
      599: ApiErrorType.server,

      300: ApiErrorType.unknown,
      405: ApiErrorType.unknown,
      499: ApiErrorType.unknown,
      600: ApiErrorType.unknown,
    };

    for (final entry in statusMappings.entries) {
      test('maps HTTP ${entry.key} to ${entry.value.name}', () {
        final result = ApiException.fromDioException(
          createDioError(
            DioExceptionType.badResponse,
            statusCode: entry.key,
          ),
        );

        expect(result.type, entry.value);

        expect(
          result.statusCode,
          entry.key,
        );
      });
    }

    // 23. Missing HTTP status code.

    test('maps response without status code to unknown', () {
      final request = RequestOptions(
        path: '/test',
      );

      final error = DioException(
        requestOptions: request,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: request,
        ),
      );

      final result = ApiException.fromDioException(
        error,
      );

      expect(result.type, ApiErrorType.unknown);
      expect(result.statusCode, isNull);
    });

    // 24. Missing HTTP response.

    test('maps badResponse without response to unknown', () {
      final result = ApiException.fromDioException(
        createDioError(
          DioExceptionType.badResponse,
        ),
      );

      expect(result.type, ApiErrorType.unknown);
      expect(result.statusCode, isNull);
    });
  });
}