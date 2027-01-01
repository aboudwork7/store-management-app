import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'invoice_item_model.dart';

enum InvoiceStatus {
  draft,
  approved,
  cancelled,
}

class InvoiceModel extends Equatable {
  final int? id;

  final int accountId;
  final int sourceCartId;

  final String invoiceNumber;

  final String customerKey;
  final String customerName;
  final String customerSnapshotJson;

  final String currencyCode;

  final int subtotalMinor;
  final int discountMinor;
  final int totalMinor;

  final InvoiceStatus status;

  final DateTime createdAt;

  final List<InvoiceItemModel> items;

  InvoiceModel({
    this.id,
    required this.accountId,
    required this.sourceCartId,
    required this.invoiceNumber,
    required this.customerKey,
    required this.customerName,
    this.customerSnapshotJson = '{}',
    this.currencyCode = 'USD',
    required this.subtotalMinor,
    required this.discountMinor,
    required this.totalMinor,
    this.status = InvoiceStatus.draft,
    required DateTime createdAt,
    required List<InvoiceItemModel> items,
  })  : createdAt = createdAt.toUtc(),
        items = List.unmodifiable(items) {
    _validate();
  }

  // Invoice validation

  void _validate() {
    const maxAmount =
        InvoiceItemModel.maxMinorAmount;

    if (id != null && id! <= 0) {
      throw ArgumentError('Invalid invoice ID');
    }

    if (accountId <= 0) {
      throw ArgumentError('Invalid account ID');
    }

    if (sourceCartId <= 0) {
      throw ArgumentError('Invalid source cart ID');
    }

    if (invoiceNumber.trim().isEmpty) {
      throw ArgumentError('Invalid invoice number');
    }

    if (customerKey.trim().isEmpty ||
        customerName.trim().isEmpty) {
      throw ArgumentError('Invalid customer');
    }

    if (!RegExp(r'^[A-Z]{3}$')
        .hasMatch(currencyCode)) {
      throw ArgumentError('Invalid currency code');
    }

    if (subtotalMinor < 0 ||
        subtotalMinor > maxAmount) {
      throw ArgumentError('Invalid subtotal');
    }

    if (discountMinor < 0 ||
        discountMinor > subtotalMinor) {
      throw ArgumentError('Invalid discount');
    }

    if (totalMinor !=
        subtotalMinor - discountMinor) {
      throw ArgumentError('Invalid invoice total');
    }

    if (items.isEmpty) {
      throw ArgumentError('Invoice items are required');
    }

    final productKeys = <String>{};

    var calculatedSubtotal = 0;
    var calculatedQuantity = 0;

    for (final item in items) {
      if (!productKeys.add(item.productKey)) {
        throw ArgumentError(
          'Duplicate invoice product',
        );
      }

      if (item.lineTotalMinor >
          maxAmount - calculatedSubtotal) {
        throw ArgumentError(
          'Invoice amount too large',
        );
      }

      if (item.quantity >
          maxAmount - calculatedQuantity) {
        throw ArgumentError(
          'Invoice quantity too large',
        );
      }

      calculatedSubtotal += item.lineTotalMinor;

      calculatedQuantity += item.quantity;
    }

    if (calculatedSubtotal != subtotalMinor) {
      throw ArgumentError(
        'Invoice subtotal does not match items',
      );
    }

    final snapshot =
        jsonDecode(customerSnapshotJson);

    if (snapshot is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid customer snapshot',
      );
    }
  }

  // Invoice status

  bool get isNew => id == null;

  bool get isDraft =>
      status == InvoiceStatus.draft;

  bool get isApproved =>
      status == InvoiceStatus.approved;

  bool get isCancelled =>
      status == InvoiceStatus.cancelled;

  // Calculated values

  int get totalProducts => items.length;

  int get totalQuantity {
    return items.fold<int>(
      0,
      (total, item) => total + item.quantity,
    );
  }

  double get subtotal =>
      subtotalMinor / 100;

  double get discount =>
      discountMinor / 100;

  double get total =>
      totalMinor / 100;

  // Customer snapshot

  Map<String, dynamic> get customerSnapshot {
    return Map<String, dynamic>.unmodifiable(
      jsonDecode(customerSnapshotJson)
          as Map<String, dynamic>,
    );
  }

  // Read from SQLite

  factory InvoiceModel.fromMap(
    Map<String, Object?> map, {
    required List<InvoiceItemModel> items,
  }) {
    return InvoiceModel(
      id: map['id'] as int?,

      accountId: map['account_id'] as int,

      sourceCartId:
          map['source_cart_id'] as int,

      invoiceNumber:
          map['invoice_number'] as String,

      customerKey:
          map['customer_key'] as String,

      customerName:
          map['customer_name'] as String,

      customerSnapshotJson:
          map['customer_snapshot_json'] as String,

      currencyCode:
          map['currency_code'] as String,

      subtotalMinor:
          map['subtotal_minor'] as int,

      discountMinor:
          map['discount_minor'] as int,

      totalMinor:
          map['total_minor'] as int,

      status: InvoiceStatus.values.byName(
        map['status'] as String,
      ),

      createdAt: DateTime.parse(
        map['created_at'] as String,
      ),

      items: items,
    );
  }

  // Save to SQLite

  Map<String, Object?> toMap() {
    return {
      if (id != null)
        'id': id,

      'account_id': accountId,

      'source_cart_id': sourceCartId,

      'invoice_number': invoiceNumber,

      'customer_key': customerKey,

      'customer_name': customerName,

      'customer_snapshot_json': customerSnapshotJson,

      'currency_code': currencyCode,

      'subtotal_minor': subtotalMinor,

      'discount_minor': discountMinor,

      'total_minor': totalMinor,

      'status': status.name,

      'created_at': createdAt.toIso8601String(),
    };
  }

  // Update ID or status only

  InvoiceModel copyWith({
    int? id,
    InvoiceStatus? status,
  }) {
    return InvoiceModel(
      id: id ?? this.id,

      accountId: accountId,

      sourceCartId: sourceCartId,

      invoiceNumber: invoiceNumber,

      customerKey: customerKey,

      customerName: customerName,

      customerSnapshotJson: customerSnapshotJson,

      currencyCode: currencyCode,

      subtotalMinor: subtotalMinor,

      discountMinor: discountMinor,

      totalMinor: totalMinor,

      status: status ?? this.status,

      createdAt: createdAt,

      items: items,
    );
  }

  @override
  List<Object?> get props => [
    id,
    accountId,
    sourceCartId,
    invoiceNumber,
    customerKey,
    customerName,
    customerSnapshotJson,
    currencyCode,
    subtotalMinor,
    discountMinor,
    totalMinor,
    status,
    createdAt,
    items,
  ];
}