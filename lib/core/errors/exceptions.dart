import 'package:dio/dio.dart';

enum ApiErrorType {
  connection,
  timeout,
  unauthorized,
  forbidden,
  notFound,
  validation,
  rateLimited,
  server,
  badCertificate,
  cancelled,
  unknown,
}

class ApiException implements Exception {
  final ApiErrorType type;
  final int? statusCode;

  const ApiException({
    required this.type,
    this.statusCode,
  });

  factory ApiException.fromDioException(DioException error) {
    final statusCode = error.response?.statusCode;

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
case DioExceptionType.sendTimeout:
case DioExceptionType.receiveTimeout:
case DioExceptionType.transformTimeout:
  return const ApiException(
    type: ApiErrorType.timeout,
  );

      case DioExceptionType.connectionError:
        return const ApiException(
          type: ApiErrorType.connection,
        );

      case DioExceptionType.badCertificate:
        return const ApiException(
          type: ApiErrorType.badCertificate,
        );

      case DioExceptionType.cancel:
        return const ApiException(
          type: ApiErrorType.cancelled,
        );

      case DioExceptionType.badResponse:
        return ApiException(
          type: _mapStatusCode(statusCode),
          statusCode: statusCode,
        );

      case DioExceptionType.unknown:
        return const ApiException(
          type: ApiErrorType.unknown,
        );
    }
  }

  static ApiErrorType _mapStatusCode(int? statusCode) {
    switch (statusCode) {
      case 400:
      case 422:
        return ApiErrorType.validation;

      case 401:
        return ApiErrorType.unauthorized;

      case 403:
        return ApiErrorType.forbidden;

      case 404:
        return ApiErrorType.notFound;

      case 429:
        return ApiErrorType.rateLimited;

      default:
        if (statusCode != null &&
            statusCode >= 500 &&
            statusCode < 600) {
          return ApiErrorType.server;
        }

        return ApiErrorType.unknown;
    }
  }
}