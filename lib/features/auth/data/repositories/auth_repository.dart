import 'package:store/core/errors/exceptions.dart';

import '../datasources/auth_local_datasource.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/auth_user_model.dart';

class AuthRepository {
  final AuthRemoteDataSource remoteDataSource;
  final AuthLocalDataSource localDataSource;

  const AuthRepository({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  // Login

  Future<AuthUserModel> login({
    required String username,
    required String password,
  }) async {
    final response = await remoteDataSource.login(
      username: username,
      password: password,
    );

    await localDataSource.saveTokens(response.tokens);

    return response.user;
  }

  // Restore session

  Future<AuthUserModel?> restoreSession() async {
    final hasSession = await localDataSource.hasSession();

    if (!hasSession) {
      return null;
    }

    try {
      return await remoteDataSource.getCurrentUser();
    } on ApiException catch (error) {
      if (error.type == ApiErrorType.unauthorized) {
        return null;
      }

      rethrow;
    }
  }

  // Get current user

  Future<AuthUserModel> getCurrentUser() async {
    return await remoteDataSource.getCurrentUser();
  }

  // Logout

  Future<void> logout() async {
    await localDataSource.clearSession();
  }

  // Check stored session

  Future<bool> hasSession() async {
    return await localDataSource.hasSession();
  }
}