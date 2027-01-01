import 'package:equatable/equatable.dart';

class AddressModel extends Equatable {
  final String street;
  final String city;
  final String state;
  final String stateCode;
  final String postalCode;
  final String country;

  const AddressModel({
    this.street = '',
    this.city = '',
    this.state = '',
    this.stateCode = '',
    this.postalCode = '',
    this.country = '',
  });

  String get fullAddress => [
        street,
        city,
        state,
        postalCode,
        country,
      ].where((value) => value.isNotEmpty).join(', ');

  factory AddressModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AddressModel(
      street: json['address'] as String? ?? '',
      city: json['city'] as String? ?? '',
      state: json['state'] as String? ?? '',
      stateCode: json['stateCode'] as String? ?? '',
      postalCode: json['postalCode'] as String? ?? '',
      country: json['country'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'address': street,
      'city': city,
      'state': state,
      'stateCode': stateCode,
      'postalCode': postalCode,
      'country': country,
    };
  }

  AddressModel copyWith({
    String? street,
    String? city,
    String? state,
    String? stateCode,
    String? postalCode,
    String? country,
  }) {
    return AddressModel(
      street: street ?? this.street,
      city: city ?? this.city,
      state: state ?? this.state,
      stateCode: stateCode ?? this.stateCode,
      postalCode: postalCode ?? this.postalCode,
      country: country ?? this.country,
    );
  }

  @override
  List<Object?> get props => [
        street,
        city,
        state,
        stateCode,
        postalCode,
        country,
      ];
}