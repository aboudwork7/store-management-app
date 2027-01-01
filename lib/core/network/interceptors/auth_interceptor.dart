import 'package:dio/dio.dart';

import '../../storage/secure_storage_service.dart';
import '../api_endpoints.dart';

class AuthInterceptor extends Interceptor {
  final TokenStorage tokenStorage;
  final Dio dio;
  final void Function()? onSessionExpired;

  static const _generationKey = 'auth_generation';
  static const _revisionKey = 'auth_revision';
  static const _retryKey = 'auth_retried';

  final Map<(int, int), Future<bool>> _refreshes = {};

  final Dio _refreshDio = Dio(
    BaseOptions(
      baseUrl: ApiEndpoints.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
      followRedirects: false,
      headers: {
        'Content-Type': 'application/json',
      },
    ),
  );
AuthInterceptor({
  required this.tokenStorage,
  required this.dio,
  this.onSessionExpired,
  HttpClientAdapter? refreshHttpClientAdapter,
}) {
  if (refreshHttpClientAdapter != null) {
    _refreshDio.httpClientAdapter =
        refreshHttpClientAdapter;
  }
}
  bool _isTrustedRequest(RequestOptions options) {
    final uri = options.uri;
    final apiUri = Uri.parse(ApiEndpoints.baseUrl);

    return uri.scheme == apiUri.scheme &&
        uri.host == apiUri.host &&
        uri.port == apiUri.port &&
        uri.path != ApiEndpoints.login &&
        uri.path != ApiEndpoints.refreshToken;
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isTrustedRequest(options)) {
      handler.next(options);
      return;
    }

    try {
      final session = await tokenStorage.readSession();

      final expectedGeneration =
          options.extra[_generationKey];

      if (expectedGeneration != null &&
          session?.generation != expectedGeneration) {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.cancel,
            error: StateError('Session changed'),
          ),
        );
        return;
      }

      if (session != null) {
        options.headers['Authorization'] =
            'Bearer ${session.tokens.accessToken}';

        options.extra[_generationKey] =
            session.generation;

        options.extra[_revisionKey] =
            session.revision;

        options.followRedirects = false;
      }

      handler.next(options);
    } catch (_) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: StateError('Unable to read session'),
        ),
      );
    }
  }

  Future<void> _expireSession(
    StoredSession session,
  ) async {
    final cleared =
        await tokenStorage.clearIfCurrent(session);

    if (cleared) {
      onSessionExpired?.call();
    }
  }

  Future<bool> _refresh(
    StoredSession session,
  ) async {
    try {
      final response =
          await _refreshDio.post<Map<String, dynamic>>(
        ApiEndpoints.refreshToken,
        data: {
          'refreshToken': session.tokens.refreshToken,
        },
      );

      final data = response.data;
      final accessToken = data?['accessToken'];
      final refreshToken = data?['refreshToken'];

      if (accessToken is! String ||
          refreshToken is! String ||
          accessToken.isEmpty ||
          refreshToken.isEmpty) {
        throw const FormatException(
          'Invalid refresh response',
        );
      }

      return await tokenStorage.updateTokens(
        session,
        AuthTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        ),
      );
    } catch (_) {
      await _expireSession(session);
      return false;
    }
  }

  Future<bool> _refreshOnce(
    StoredSession session,
  ) async {
    final key = (
      session.generation,
      session.revision,
    );

    final activeRefresh = _refreshes[key];

    if (activeRefresh != null) {
      return activeRefresh;
    }

    final future = _refresh(session);
    _refreshes[key] = future;

    try {
      return await future;
    } finally {
      _refreshes.remove(key);
    }
  }

  @override
  void onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;

    if (err.response?.statusCode != 401 ||
        !_isTrustedRequest(request) ||
        request.extra[_generationKey] is! int) {
      handler.next(err);
      return;
    }

    try {
      final session = await tokenStorage.readSession();

      if (session == null ||
          session.generation !=
              request.extra[_generationKey]) {
        handler.next(err);
        return;
      }

      if (request.extra[_retryKey] == true) {
        if (session.revision ==
            request.extra[_revisionKey]) {
          await _expireSession(session);
        }

        handler.next(err);
        return;
      }

      if (session.revision ==
          request.extra[_revisionKey]) {
        final refreshed = await _refreshOnce(session);

        if (!refreshed) {
          handler.next(err);
          return;
        }
      }

      if (request.data is FormData ||
          request.data is Stream<dynamic> ||
          request.cancelToken?.isCancelled == true) {
        handler.next(err);
        return;
      }

      final retryRequest = request.copyWith(
        extra: {
          ...request.extra,
          _retryKey: true,
        },
      );

      final response =
          await dio.fetch<dynamic>(retryRequest);

      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    } catch (_) {
      handler.next(err);
    }
  }
}