import 'package:equatable/equatable.dart';

class ProductModel extends Equatable {
  final String recordKey;
  final int? remoteId;
  final String title;
  final String description;
  final String category;
  final double price;
  final double rating;
  final int stock;
  final String thumbnail;
  final List<String> images;

  ProductModel({
    required this.recordKey,
    this.remoteId,
    required this.title,
    this.description = '',
    required this.category,
    required this.price,
    this.rating = 0,
    required this.stock,
    this.thumbnail = '',
    List<String> images = const [],
  }) : images = List.unmodifiable(images);

  bool get isLocal => remoteId == null;

  bool get isOutOfStock => stock == 0;

  bool get isLowStock => stock > 0 && stock <= 10;

  int get priceMinor => (price * 100).round();

  factory ProductModel.fromJson(
    Map<String, dynamic> json, {
    String? recordKey,
  }) {
    final id = json['id'];

    if (id != null && (id is! int || id <= 0)) {
      throw const FormatException('Invalid product ID');
    }

    final remoteId = id as int?;

    if (remoteId == null && recordKey == null) {
      throw const FormatException('Missing product key');
    }

    final title = json['title'];
    final category = json['category'];
    final price = json['price'];
    final stock = json['stock'];

    if (title is! String ||
        category is! String ||
        price is! num ||
        !price.isFinite ||
        price < 0 ||
        stock is! int ||
        stock < 0) {
      throw const FormatException('Invalid product data');
    }

    final images = json['images'] ?? const <String>[];

    if (images is! List ||
        images.any((item) => item is! String)) {
      throw const FormatException('Invalid product images');
    }

    return ProductModel(
      recordKey: recordKey ?? 'remote:$remoteId',
      remoteId: remoteId,
      title: title,
      description: json['description'] as String? ?? '',
      category: category,
      price: price.toDouble(),
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      stock: stock,
      thumbnail: json['thumbnail'] as String? ?? '',
      images: List<String>.from(images),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (remoteId != null) 'id': remoteId,
      'title': title,
      'description': description,
      'category': category,
      'price': price,
      'rating': rating,
      'stock': stock,
      'thumbnail': thumbnail,
      'images': images,
    };
  }

  ProductModel copyWith({
    String? title,
    String? description,
    String? category,
    double? price,
    double? rating,
    int? stock,
    String? thumbnail,
    List<String>? images,
  }) {
    return ProductModel(
      recordKey: recordKey,
      remoteId: remoteId,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      price: price ?? this.price,
      rating: rating ?? this.rating,
      stock: stock ?? this.stock,
      thumbnail: thumbnail ?? this.thumbnail,
      images: images ?? this.images,
    );
  }

  @override
  List<Object?> get props => [
        recordKey,
        remoteId,
        title,
        description,
        category,
        price,
        rating,
        stock,
        thumbnail,
        images,
      ];
}