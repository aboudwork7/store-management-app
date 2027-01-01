import 'package:equatable/equatable.dart';

class AuthUserModel extends Equatable {
  final int id;
  final String username;
  final String firstName;
  final String lastName;
  final String email;
  final String? image;

  const AuthUserModel({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.image,
  });

  factory AuthUserModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final id = json['id'];
    final username = json['username'];
    final firstName = json['firstName'];
    final lastName = json['lastName'];
    final email = json['email'];
    final image = json['image'];

    if (id is! int ||
        id <= 0 ||
        username is! String ||
        username.trim().isEmpty ||
        firstName is! String ||
        lastName is! String ||
        email is! String) {
      throw const FormatException(
        'Invalid authenticated user data',
      );
    }

    return AuthUserModel(
      id: id,
      username: username,
      firstName: firstName,
      lastName: lastName,
      email: email,
      image: image is String ? image : null,
    );
  }

  String get fullName =>
      '$firstName $lastName'.trim();

  @override
  List<Object?> get props => [
        id,
        username,
        firstName,
        lastName,
        email,
        image,
      ];
}