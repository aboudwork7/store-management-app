import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../storage/secure_storage_service.dart';
import 'api_endpoints.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/logging_interceptor.dart';

class ApiClient {
  final Dio dio;

  ApiClient({
    required TokenStorage tokenStorage,
    String baseUrl = ApiEndpoints.baseUrl,
    void Function()? onSessionExpired,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            followRedirects: false,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        ) {

    if (kDebugMode) {
      dio.interceptors.add(
        LoggingInterceptor(),
      );
    }

    dio.interceptors.add(
      AuthInterceptor(
        tokenStorage: tokenStorage,
        dio: dio,
        onSessionExpired: onSessionExpired,
      ),
    );
  }
}