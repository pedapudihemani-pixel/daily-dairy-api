class ProductModel {
  final String id;
  final String name;
  final String unit;
  final int pricePaise;
  final String category;
  final String imageEmoji;
  final String imageUrl;
  final String description;
  final bool isActive;

  const ProductModel({
    required this.id,
    required this.name,
    required this.unit,
    required this.pricePaise,
    required this.category,
    required this.imageEmoji,
    this.imageUrl = '',
    required this.description,
    required this.isActive,
  });

  factory ProductModel.fromJson(Map<String, dynamic> j) => ProductModel(
        id: j['id'] as String,
        name: j['name'] as String,
        unit: j['unit'] as String,
        pricePaise: (j['price_paise'] as num).toInt(),
        category: (j['category'] as String?) ?? 'Milk',
        imageEmoji: (j['image_emoji'] as String?) ?? '🥛',
        imageUrl: (j['image_url'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
        isActive: (j['is_active'] as num?) == 1 || j['is_active'] == true,
      );
}
