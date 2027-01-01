import 'package:equatable/equatable.dart';

enum DiscountType {
  none,
  fixed,
  percentage,
}

class DiscountModel extends Equatable {
  final DiscountType type;
  final int value;

  const DiscountModel._({
    required this.type,
    required this.value,
  });

  const DiscountModel.none()
      : type = DiscountType.none,
        value = 0;

  factory DiscountModel.fixed(int amountMinor) {
    if (amountMinor < 0) {
      throw ArgumentError(
        'Discount cannot be negative',
      );
    }

    return DiscountModel._(
      type: DiscountType.fixed,
      value: amountMinor,
    );
  }

  factory DiscountModel.percentage(int basisPoints) {
    if (basisPoints < 0 || basisPoints > 10000) {
      throw ArgumentError(
        'Percentage must be between 0 and 100',
      );
    }

    return DiscountModel._(
      type: DiscountType.percentage,
      value: basisPoints,
    );
  }

  bool get hasDiscount =>
      type != DiscountType.none && value > 0;

  int get amountMinor =>
      type == DiscountType.fixed ? value : 0;

  double get percentage =>
      type == DiscountType.percentage
          ? value / 100
          : 0;

  factory DiscountModel.fromMap(
    Map<String, Object?> map,
  ) {
    final type = map['discount_type'];
    final value = map['discount_value'];

    if (value is! int || value < 0) {
      throw const FormatException(
        'Invalid discount value',
      );
    }

    return switch (type) {
      'none' when value == 0 => const DiscountModel.none(),
      'fixed' => DiscountModel.fixed(value),
      'percentage' when value <= 10000 =>
        DiscountModel.percentage(value),
      _ => throw const FormatException(
          'Invalid discount type or value',
        ),
    };
  }

  Map<String, Object?> toMap() {
    return {
      'discount_type': type.name,
      'discount_value': value,
    };
  }

  @override
  List<Object?> get props => [
        type,
        value,
      ];
}