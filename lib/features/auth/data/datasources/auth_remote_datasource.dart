import 'package:store/core/network/api_client.dart';
import 'package:store/core/network/api_endpoints.dart';
import 'package:store/core/network/api_error_handler.dart';

import '../models/auth_user_model.dart';
import '../models/login_response_model.dart';

class AuthRemoteDataSource {
  final ApiClient apiClient;

  const AuthRemoteDataSource({
    required this.apiClient,
  });

  // Login

  Future<LoginResponseModel> login({
    required String username,
    required String password,
  }) async {
    return ApiErrorHandler.execute(() async {
      final response = await apiClient.dio.post<dynamic>(
        ApiEndpoints.login,
        data: {
          'username': username.trim(),
          'password': password,
          'expiresInMins': 60,
        },
      );

      final data = response.data;

      if (data is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid login response',
        );
      }

      return LoginResponseModel.fromJson(data);
    });
  }

  // Get current authenticated user

  Future<AuthUserModel> getCurrentUser() async {
    return ApiErrorHandler.execute(() async {
      final response = await apiClient.dio.get<dynamic>(
        ApiEndpoints.me,
      );

      final data = response.data;

      if (data is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid user response',
        );
      }

      return AuthUserModel.fromJson(data);
    });
  }
}