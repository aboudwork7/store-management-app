import 'package:equatable/equatable.dart';

class CartTotals extends Equatable {
  final int subtotalMinor;
  final int discountMinor;
  final int totalMinor;

  final int totalProducts;
  final int totalQuantity;

  const CartTotals({
    required this.subtotalMinor,
    required this.discountMinor,
    required this.totalMinor,
    required this.totalProducts,
    required this.totalQuantity,
  });

  const CartTotals.empty()
      : subtotalMinor = 0,
        discountMinor = 0,
        totalMinor = 0,
        totalProducts = 0,
        totalQuantity = 0;

  @override
  List<Object?> get props => [
        subtotalMinor,
        discountMinor,
        totalMinor,
        totalProducts,
        totalQuantity,
      ];
}