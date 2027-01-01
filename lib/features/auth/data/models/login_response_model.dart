import 'package:store/features/auth/data/models/auth_user_model.dart';
import 'package:store/features/auth/data/models/token_model.dart';

class LoginResponseModel {
  final AuthUserModel user;
  final TokenModel tokens;

  const LoginResponseModel({
    required this.user,
    required this.tokens,
  });

  factory LoginResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return LoginResponseModel(
      user: AuthUserModel.fromJson(json),
      tokens: TokenModel.fromJson(json),
    );
  }
}