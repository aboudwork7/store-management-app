import 'package:equatable/equatable.dart';

import 'package:store/features/carts/data/models/cart_item_model.dart';

class InvoiceItemModel extends Equatable {
  static const int maxMinorAmount =
      CartItemModel.maxMinorAmount;

  final String productKey;
  final String productName;

  final int unitPriceMinor;
  final int quantity;

  InvoiceItemModel({
    required this.productKey,
    required this.productName,
    required this.unitPriceMinor,
    required this.quantity,
  }) {
    if (productKey.trim().isEmpty) {
      throw ArgumentError('Invalid product key');
    }

    if (productName.trim().isEmpty) {
      throw ArgumentError('Invalid product name');
    }

    if (quantity <= 0 ||
        quantity > maxMinorAmount) {
      throw ArgumentError('Invalid quantity');
    }

    if (unitPriceMinor < 0) {
      throw ArgumentError('Invalid unit price');
    }

    if (unitPriceMinor >
        maxMinorAmount ~/ quantity) {
      throw ArgumentError('Invoice item amount too large');
    }
  }

  // Calculated values

  int get lineTotalMinor =>
      unitPriceMinor * quantity;

  double get unitPrice =>
      unitPriceMinor / 100;

  double get lineTotal =>
      lineTotalMinor / 100;

  // Create from cart item

  factory InvoiceItemModel.fromCartItem(
    CartItemModel item,
  ) {
    return InvoiceItemModel(
      productKey: item.productKey,
      productName: item.productName,
      unitPriceMinor: item.unitPriceMinor,
      quantity: item.quantity,
    );
  }

  // Read from SQLite

  factory InvoiceItemModel.fromMap(
    Map<String, Object?> map,
  ) {
    final item = InvoiceItemModel(
      productKey: map['product_key'] as String,

      productName: map['product_name'] as String,

      unitPriceMinor:
          map['unit_price_minor'] as int,

      quantity: map['quantity'] as int,
    );

    final storedTotal =
        map['line_total_minor'] as int;

    if (storedTotal != item.lineTotalMinor) {
      throw StateError(
        'Invalid stored invoice item total',
      );
    }

    return item;
  }

  // Save to SQLite

  Map<String, Object?> toMap({
    required int invoiceId,
  }) {
    if (invoiceId <= 0) {
      throw ArgumentError('Invalid invoice ID');
    }

    return {
      'invoice_id': invoiceId,
      'product_key': productKey,
      'product_name': productName,
      'unit_price_minor': unitPriceMinor,
      'quantity': quantity,
      'line_total_minor': lineTotalMinor,
    };
  }

  @override
  List<Object?> get props => [
    productKey,
    productName,
    unitPriceMinor,
    quantity,
  ];
}