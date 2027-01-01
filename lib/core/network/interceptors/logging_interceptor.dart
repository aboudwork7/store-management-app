import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class LoggingInterceptor extends Interceptor {
  static const String _timerKey = 'request_timer';

  static const Set<String> _safeSegments = {
    'auth',
    'login',
    'me',
    'refresh',
    'products',
    'search',
    'add',
    'categories',
    'category-list',
    'category',
    'users',
    'filter',
    'carts',
    'user',
    'todos',
  };

  String _safePath(RequestOptions options) {
    final segments = options.uri.pathSegments.map(
      (segment) => _safeSegments.contains(segment)
          ? segment
          : ':value',
    );

    return '/${segments.join('/')}';
  }

  String _duration(RequestOptions options) {
    final timer = options.extra.remove(_timerKey);

    if (timer is! Stopwatch) return '';

    timer.stop();

    return ' (${timer.elapsedMilliseconds} ms)';
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      options.extra[_timerKey] = Stopwatch()..start();

      debugPrint(
        '[API REQUEST] '
        '${options.method} ${_safePath(options)}',
      );
    }

    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      debugPrint(
        '[API RESPONSE] '
        '${response.statusCode} '
        '${response.requestOptions.method} '
        '${_safePath(response.requestOptions)}'
        '${_duration(response.requestOptions)}',
      );
    }

    handler.next(response);
  }

  @override
  void onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      debugPrint(
        '[API ERROR] '
        '${err.response?.statusCode ?? '-'} '
        '${err.type.name} '
        '${err.requestOptions.method} '
        '${_safePath(err.requestOptions)}'
        '${_duration(err.requestOptions)}',
      );
    }

    handler.next(err);
  }
}