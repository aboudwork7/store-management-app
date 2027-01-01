import 'package:store/core/storage/secure_storage_service.dart';

class AuthLocalDataSource {
  final TokenStorage tokenStorage;

  const AuthLocalDataSource({
    required this.tokenStorage,
  });

  // Save authentication tokens

  Future<void> saveTokens(AuthTokens tokens) async {
    await tokenStorage.saveTokens(tokens);
  }

  // Read authentication tokens

  Future<AuthTokens?> getTokens() async {
    return await tokenStorage.readTokens();
  }

  // Check whether a stored session exists

  Future<bool> hasSession() async {
    final tokens = await getTokens();

    return tokens != null;
  }

  // Clear authentication tokens

  Future<void> clearSession() async {
    await tokenStorage.clearTokens();
  }
}       