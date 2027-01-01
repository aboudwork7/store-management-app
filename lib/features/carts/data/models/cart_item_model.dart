import 'package:equatable/equatable.dart';

import '../../../products/data/models/product_model.dart';

class CartItemModel extends Equatable {
  static const int maxMinorAmount = 9007199254740991;

  final String productKey;
  final String productName;
  final int unitPriceMinor;
  final int quantity;
  final String thumbnail;

  final int? remoteTotalMinor;
  final int? remoteDiscountedTotalMinor;

  CartItemModel({
    required this.productKey,
    required this.productName,
    required this.unitPriceMinor,
    required this.quantity,
    this.thumbnail = '',
    this.remoteTotalMinor,
    this.remoteDiscountedTotalMinor,
  }) {
    if (productKey.trim().isEmpty ||
        productName.trim().isEmpty ||
        unitPriceMinor < 0 ||
        quantity <= 0) {
      throw ArgumentError('Invalid cart item');
    }

    if (unitPriceMinor > maxMinorAmount ~/ quantity) {
      throw ArgumentError('Cart item amount is too large');
    }

    if (!_isValidOptionalAmount(remoteTotalMinor) ||
        !_isValidOptionalAmount(remoteDiscountedTotalMinor)) {
      throw ArgumentError('Invalid remote cart amount');
    }
  }

  int get lineTotalMinor =>
      unitPriceMinor * quantity;

  int get displayTotalMinor =>
      remoteTotalMinor ?? lineTotalMinor;

  int get displayDiscountedTotalMinor =>
      remoteDiscountedTotalMinor ?? displayTotalMinor;

  int? get remoteProductId {
    if (!productKey.startsWith('remote:')) {
      return null;
    }

    return int.tryParse(
      productKey.substring('remote:'.length),
    );
  }

  bool get isLocalProduct => remoteProductId == null;

  // Create an item from a selected product.
  factory CartItemModel.fromProduct(
    ProductModel product, {
    int quantity = 1,
  }) {
    if (quantity > product.stock) {
      throw ArgumentError(
        'Quantity exceeds available stock',
      );
    }

    return CartItemModel(
      productKey: product.recordKey,
      productName: product.title,
      unitPriceMinor: product.priceMinor,
      quantity: quantity,
      thumbnail: product.thumbnail,
    );
  }

  // Convert a remote cart item.
  factory CartItemModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final id = json['id'];
    final title = json['title'];
    final quantity = json['quantity'];

    if (id is! int ||
        id <= 0 ||
        title is! String ||
        quantity is! int ||
        quantity <= 0) {
      throw const FormatException(
        'Invalid remote cart item',
      );
    }

    return CartItemModel(
      productKey: 'remote:$id',
      productName: title,
      unitPriceMinor: moneyToMinor(json['price']),
      quantity: quantity,
      thumbnail: json['thumbnail'] as String? ?? '',
      remoteTotalMinor: json['total'] == null
          ? null
          : moneyToMinor(json['total']),
      remoteDiscountedTotalMinor:
          json['discountedTotal'] == null
              ? null
              : moneyToMinor(json['discountedTotal']),
    );
  }

  // Convert a locally stored cart item.
  factory CartItemModel.fromMap(
    Map<String, Object?> map,
  ) {
    return CartItemModel(
      productKey: map['product_key'] as String,
      productName: map['product_name'] as String,
      unitPriceMinor: map['unit_price_minor'] as int,
      quantity: map['quantity'] as int,
    );
  }

  // Convert to a database record.
  Map<String, Object?> toMap({
    required int cartId,
  }) {
    return {
      'cart_id': cartId,
      'product_key': productKey,
      'product_name': productName,
      'unit_price_minor': unitPriceMinor,
      'quantity': quantity,
    };
  }

  // Convert to an editable draft item.
  CartItemModel toDraftItem() {
    return copyWith();
  }

  // Update local item data.
  CartItemModel copyWith({
    String? productName,
    int? unitPriceMinor,
    int? quantity,
    String? thumbnail,
  }) {
    return CartItemModel(
      productKey: productKey,
      productName: productName ?? this.productName,
      unitPriceMinor:
          unitPriceMinor ?? this.unitPriceMinor,
      quantity: quantity ?? this.quantity,
      thumbnail: thumbnail ?? this.thumbnail,
    );
  }

  // Convert external monetary values to minor units.
  static int moneyToMinor(Object? value) {
    if (value is! num ||
        !value.isFinite ||
        value < 0) {
      throw const FormatException(
        'Invalid monetary value',
      );
    }

    final scaled = value.toDouble() * 100;

    if (!scaled.isFinite ||
        scaled > maxMinorAmount) {
      throw const FormatException(
        'Monetary value is too large',
      );
    }

    return scaled.round();
  }

  static bool _isValidOptionalAmount(int? value) {
    return value == null ||
        (value >= 0 && value <= maxMinorAmount);
  }

  @override
  List<Object?> get props => [
        productKey,
        productName,
        unitPriceMinor,
        quantity,
        thumbnail,
        remoteTotalMinor,
        remoteDiscountedTotalMinor,
      ];
}