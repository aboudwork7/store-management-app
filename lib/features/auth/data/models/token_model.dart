import 'package:store/core/storage/secure_storage_service.dart';

class TokenModel extends AuthTokens {
  const TokenModel({
    required super.accessToken,
    required super.refreshToken,
  });

  factory TokenModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final accessToken = json['accessToken'];
    final refreshToken = json['refreshToken'];

    if (accessToken is! String ||
        refreshToken is! String ||
        accessToken.isEmpty ||
        refreshToken.isEmpty) {
      throw const FormatException(
        'Invalid authentication tokens',
      );
    }

    return TokenModel(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }
}