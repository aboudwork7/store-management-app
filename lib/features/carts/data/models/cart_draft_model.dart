import 'package:equatable/equatable.dart';

import 'cart_item_model.dart';
import 'discount_model.dart';

enum CartDraftStatus {
  draft,
  invoiced,
}

class CartDraftModel extends Equatable {
  final int? id;
  final int accountId;

  final String customerKey;
  final String customerName;
  final String currencyCode;

  final DiscountModel discount;
  final CartDraftStatus status;
  final List<CartItemModel> items;

  final DateTime createdAt;
  final DateTime updatedAt;

  CartDraftModel({
    this.id,
    required this.accountId,
    this.customerKey = '',
    this.customerName = '',
    this.currencyCode = 'USD',
    this.discount = const DiscountModel.none(),
    this.status = CartDraftStatus.draft,
    List<CartItemModel> items = const [],
    required this.createdAt,
    required this.updatedAt,
  }) : items = List.unmodifiable(items);

  bool get isNew => id == null;

  bool get isInvoiced =>
      status == CartDraftStatus.invoiced;

  bool get hasCustomer =>
      customerKey.trim().isNotEmpty &&
      customerName.trim().isNotEmpty;

  bool get isEmpty => items.isEmpty;

  int get totalProducts => items.length;

  String? get recordKey {
    final cartId = id;

    if (cartId == null) {
      return null;
    }

    return 'local:$cartId';
  }

  // Create an empty local draft.
  factory CartDraftModel.empty({
    required int accountId,
  }) {
    final now = DateTime.now().toUtc();

    return CartDraftModel(
      accountId: accountId,
      createdAt: now,
      updatedAt: now,
    );
  }

  // Read a saved cart draft from SQLite.
  factory CartDraftModel.fromMap(
    Map<String, Object?> map, {
    required List<CartItemModel> items,
  }) {
    final status = switch (map['status']) {
      'draft' => CartDraftStatus.draft,
      'invoiced' => CartDraftStatus.invoiced,
      _ => throw const FormatException(
          'Invalid cart draft status',
        ),
    };

    return CartDraftModel(
      id: map['id'] as int,
      accountId: map['account_id'] as int,
      customerKey: map['customer_key'] as String,
      customerName: map['customer_name'] as String,
      currencyCode: map['currency_code'] as String,
      discount: DiscountModel.fromMap(map),
      status: status,
      items: items,
      createdAt: DateTime.parse(
        map['created_at'] as String,
      ),
      updatedAt: DateTime.parse(
        map['updated_at'] as String,
      ),
    );
  }

  // Convert draft metadata to database record.
  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'account_id': accountId,
      'customer_key': customerKey,
      'customer_name': customerName,
      'currency_code': currencyCode,
      ...discount.toMap(),
      'status': status.name,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  CartDraftModel copyWith({
    int? id,
    String? customerKey,
    String? customerName,
    String? currencyCode,
    DiscountModel? discount,
    CartDraftStatus? status,
    List<CartItemModel>? items,
    DateTime? updatedAt,
  }) {
    return CartDraftModel(
      id: id ?? this.id,
      accountId: accountId,
      customerKey: customerKey ?? this.customerKey,
      customerName: customerName ?? this.customerName,
      currencyCode: currencyCode ?? this.currencyCode,
      discount: discount ?? this.discount,
      status: status ?? this.status,
      items: items ?? this.items,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        accountId,
        customerKey,
        customerName,
        currencyCode,
        discount,
        status,
        items,
        createdAt,
        updatedAt,
      ];
}