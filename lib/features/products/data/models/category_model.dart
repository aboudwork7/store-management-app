import 'package:equatable/equatable.dart';

class CategoryModel extends Equatable {
  final String slug;
  final String name;
  final String url;

  const CategoryModel({
    required this.slug,
    required this.name,
    required this.url,
  });

  factory CategoryModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final slug = json['slug'];
    final name = json['name'];
    final url = json['url'];

    if (slug is! String ||
        name is! String ||
        url is! String) {
      throw const FormatException('Invalid category data');
    }

    return CategoryModel(
      slug: slug,
      name: name,
      url: url,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'slug': slug,
      'name': name,
      'url': url,
    };
  }

  @override
  List<Object?> get props => [
        slug,
        name,
        url,
      ];
}