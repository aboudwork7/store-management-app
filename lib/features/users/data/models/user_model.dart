import 'package:equatable/equatable.dart';

import 'address_model.dart';

class UserModel extends Equatable {
  final String recordKey;
  final int? remoteId;

  final String firstName;
  final String lastName;
  final String username;

  final String email;
  final String phone;
  final String gender;
  final int? age;

  final String image;
  final String role;

  final AddressModel address;

  final String companyName;
  final String jobTitle;
  final String department;

  const UserModel({
    required this.recordKey,
    this.remoteId,
    required this.firstName,
    required this.lastName,
    this.username = '',
    required this.email,
    this.phone = '',
    this.gender = '',
    this.age,
    this.image = '',
    this.role = 'user',
    this.address = const AddressModel(),
    this.companyName = '',
    this.jobTitle = '',
    this.department = '',
  });

  String get fullName =>
      '$firstName $lastName'.trim();

  bool get isLocal => remoteId == null;

  factory UserModel.fromJson(
    Map<String, dynamic> json, {
    String? recordKey,
  }) {
    final id = json['id'];

    if (id != null && (id is! int || id <= 0)) {
      throw const FormatException('Invalid user ID');
    }

    final remoteId = id as int?;

    if (remoteId == null && recordKey == null) {
      throw const FormatException('Missing user key');
    }

    final firstName = json['firstName'];
    final lastName = json['lastName'];
    final email = json['email'];
    final age = json['age'];

    if (firstName is! String ||
        lastName is! String ||
        email is! String) {
      throw const FormatException('Invalid user data');
    }

    if (age != null && (age is! int || age < 0)) {
      throw const FormatException('Invalid user age');
    }

    final addressData = json['address'];
    final companyData = json['company'];

    final address = addressData is Map<String, dynamic>
        ? AddressModel.fromJson(addressData)
        : const AddressModel();

    final company = companyData is Map<String, dynamic>
        ? companyData
        : const <String, dynamic>{};

    return UserModel(
      recordKey: recordKey ?? 'remote:$remoteId',
      remoteId: remoteId,
      firstName: firstName,
      lastName: lastName,
      username: json['username'] as String? ?? '',
      email: email,
      phone: json['phone'] as String? ?? '',
      gender: json['gender'] as String? ?? '',
      age: age as int?,
      image: json['image'] as String? ?? '',
      role: json['role'] as String? ?? 'user',
      address: address,
      companyName: company['name'] as String? ?? '',
      jobTitle: company['title'] as String? ?? '',
      department: company['department'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (remoteId != null) 'id': remoteId,
      'firstName': firstName,
      'lastName': lastName,
      'username': username,
      'email': email,
      'phone': phone,
      'gender': gender,
      if (age != null) 'age': age,
      'image': image,
      'role': role,
      'address': address.toJson(),
      'company': {
        'name': companyName,
        'title': jobTitle,
        'department': department,
      },
    };
  }

  UserModel copyWith({
    String? firstName,
    String? lastName,
    String? username,
    String? email,
    String? phone,
    String? gender,
    int? age,
    String? image,
    String? role,
    AddressModel? address,
    String? companyName,
    String? jobTitle,
    String? department,
    bool clearAge = false,
  }) {
    return UserModel(
      recordKey: recordKey,
      remoteId: remoteId,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      username: username ?? this.username,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      age: clearAge ? null : age ?? this.age,
      image: image ?? this.image,
      role: role ?? this.role,
      address: address ?? this.address,
      companyName: companyName ?? this.companyName,
      jobTitle: jobTitle ?? this.jobTitle,
      department: department ?? this.department,
    );
  }

  @override
  List<Object?> get props => [
        recordKey,
        remoteId,
        firstName,
        lastName,
        username,
        email,
        phone,
        gender,
        age,
        image,
        role,
        address,
        companyName,
        jobTitle,
        department,
      ];
}