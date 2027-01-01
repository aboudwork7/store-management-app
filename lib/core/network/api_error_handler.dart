import 'package:dio/dio.dart';

import '../errors/exceptions.dart';

class ApiErrorHandler {
  ApiErrorHandler._();

  static ApiException handle(Object error) {
    if (error is ApiException) {
      return error;
    }

    if (error is DioException) {
      return ApiException.fromDioException(error);
    }

    return const ApiException(
      type: ApiErrorType.unknown,
    );
  }

  static Future<T> execute<T>(
    Future<T> Function() operation,
  ) async {
    try {
      return await operation();
    } on DioException catch (err, stackTrace) {
      Error.throwWithStackTrace(
        handle(err),
        stackTrace,
      );
    } on FormatException catch (err, stackTrace) {
      Error.throwWithStackTrace(
        handle(err),
        stackTrace,
      );
    }
  }
}