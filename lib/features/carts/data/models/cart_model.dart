import 'package:equatable/equatable.dart';

import 'cart_item_model.dart';

class CartModel extends Equatable {
  final int id;
  final int userId;
  final List<CartItemModel> items;

  final int totalMinor;
  final int discountedTotalMinor;

  final int totalProducts;
  final int totalQuantity;

  final String currencyCode;

  CartModel({
    required this.id,
    required this.userId,
    required List<CartItemModel> items,
    required this.totalMinor,
    required this.discountedTotalMinor,
    required this.totalProducts,
    required this.totalQuantity,
    this.currencyCode = 'USD',
  }) : items = List.unmodifiable(items);

  String get recordKey => 'remote:$id';

  String get customerKey => 'remote:$userId';

  int get discountMinor =>
      totalMinor - discountedTotalMinor;

  factory CartModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final id = json['id'];
    final userId = json['userId'];
    final products = json['products'];
    final totalProducts = json['totalProducts'];
    final totalQuantity = json['totalQuantity'];

    if (id is! int ||
        id <= 0 ||
        userId is! int ||
        userId <= 0 ||
        products is! List ||
        totalProducts is! int ||
        totalProducts < 0 ||
        totalQuantity is! int ||
        totalQuantity < 0) {
      throw const FormatException(
        'Invalid cart data',
      );
    }

    final items = products.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid cart item',
        );
      }

      return CartItemModel.fromJson(item);
    }).toList();

    final totalMinor = CartItemModel.moneyToMinor(
      json['total'],
    );

    final discountedTotalMinor =
        CartItemModel.moneyToMinor(
      json['discountedTotal'],
    );

    if (discountedTotalMinor > totalMinor) {
      throw const FormatException(
        'Invalid cart discounted total',
      );
    }

    return CartModel(
      id: id,
      userId: userId,
      items: items,
      totalMinor: totalMinor,
      discountedTotalMinor: discountedTotalMinor,
      totalProducts: totalProducts,
      totalQuantity: totalQuantity,
    );
  }

  @override
  List<Object?> get props => [
        id,
        userId,
        items,
        totalMinor,
        discountedTotalMinor,
        totalProducts,
        totalQuantity,
        currencyCode,
      ];
}