import 'package:equatable/equatable.dart';

class DashboardSummaryModel extends Equatable {
  final int? totalProducts;
  final int? totalUsers;
  final int? totalCarts;

  final int? completedTasks;
  final int? pendingTasks;

  final List<LowStockProduct>? lowStockProducts;
  final Map<String, int>? categoryDistribution;

  const DashboardSummaryModel({
    this.totalProducts,
    this.totalUsers,
    this.totalCarts,
    this.completedTasks,
    this.pendingTasks,
    this.lowStockProducts,
    this.categoryDistribution,
  });

  int? get totalTasks {
    if (completedTasks == null ||
        pendingTasks == null) {
      return null;
    }

    return completedTasks! + pendingTasks!;
  }

  double? get taskCompletionRate {
    final total = totalTasks;

    if (total == null) return null;

    if (total == 0) return 0;

    return (completedTasks! / total) * 100;
  }

  int? get lowStockCount =>
      lowStockProducts?.length;

  DashboardSummaryModel copyWith({
    int? totalProducts,
    int? totalUsers,
    int? totalCarts,
    int? completedTasks,
    int? pendingTasks,
    List<LowStockProduct>? lowStockProducts,
    Map<String, int>? categoryDistribution,
  }) {
    return DashboardSummaryModel(
      totalProducts:
          totalProducts ?? this.totalProducts,

      totalUsers:
          totalUsers ?? this.totalUsers,

      totalCarts:
          totalCarts ?? this.totalCarts,

      completedTasks:
          completedTasks ?? this.completedTasks,

      pendingTasks:
          pendingTasks ?? this.pendingTasks,

      lowStockProducts:
          lowStockProducts ?? this.lowStockProducts,

      categoryDistribution:
          categoryDistribution ??
              this.categoryDistribution,
    );
  }

  @override
  List<Object?> get props => [
        totalProducts,
        totalUsers,
        totalCarts,
        completedTasks,
        pendingTasks,
        lowStockProducts,
        categoryDistribution,
      ];
}

class LowStockProduct extends Equatable {
  final int? id;
  final String? _recordKey;

  final String title;
  final int stock;
  final String? thumbnail;

  const LowStockProduct({
    required this.id,
    String? recordKey,
    required this.title,
    required this.stock,
    this.thumbnail,
  })  : _recordKey = recordKey,
        assert(id != null || recordKey != null);

  String get recordKey =>
      _recordKey ?? 'remote:$id';

  bool get isLocalOnly => id == null;

  factory LowStockProduct.fromJson(
    Map<String, dynamic> json,
  ) {
    final id = json['id'];
    final title = json['title'];
    final stock = json['stock'];
    final thumbnail = json['thumbnail'];

    if (id is! int ||
        id <= 0 ||
        title is! String ||
        stock is! int ||
        stock < 0) {
      throw const FormatException(
        'Invalid low stock product data',
      );
    }

    return LowStockProduct(
      id: id,
      recordKey: 'remote:$id',
      title: title,
      stock: stock,
      thumbnail:
          thumbnail is String ? thumbnail : null,
    );
  }

  @override
  List<Object?> get props => [
        id,
        recordKey,
        title,
        stock,
        thumbnail,
      ];
}