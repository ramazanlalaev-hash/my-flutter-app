/// Модель товара на складе.
///
/// Каждый товар привязан к конкретному бизнесу и имеет индивидуальный номер,
/// чтобы его было удобно упоминать в промпте бота (например: "товар №5").
class Product {
  /// Уникальный ID в Supabase
  final String id;

  /// ID бизнеса, которому принадлежит товар
  final String businessId;

  /// Индивидуальный номер товара (для упоминания в промптах)
  /// Например: "5", "A-12", "LAPTOP-001"
  final String productNumber;

  /// Название
  final String name;

  /// Подробное описание
  final String description;

  /// Цена в тенге (в копейках/тийинах, чтобы избежать float-ошибок)
  /// 280000 ₸ → хранится как 28000000
  final int priceTiyin;

  /// Остаток на складе (-1 = бесконечно / под заказ)
  final int stockQty;

  /// Категория
  final String? category;

  /// Теги для поиска
  final List<String> tags;

  /// Список URL фотографий (Supabase Storage)
  final List<String> photoUrls;

  /// Активен ли товар (можно скрыть без удаления)
  final bool isActive;

  final DateTime createdAt;
  final DateTime updatedAt;

  const Product({
    required this.id,
    required this.businessId,
    required this.productNumber,
    required this.name,
    required this.description,
    required this.priceTiyin,
    this.stockQty = -1,
    this.category,
    this.tags = const [],
    this.photoUrls = const [],
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Цена в тенге (для отображения)
  double get priceKzt => priceTiyin / 100;

  /// Форматированная цена
  String get formattedPrice {
    final kzt = priceKzt.toInt();
    // Разделитель тысяч пробелом: 280 000 ₸
    final formatted = kzt.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]} ',
        );
    return '$formatted ₸';
  }

  /// В наличии?
  bool get inStock => stockQty != 0;

  /// Главное фото (первое)
  String? get mainPhoto => photoUrls.isNotEmpty ? photoUrls.first : null;

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      businessId: json['business_id'] as String,
      productNumber: json['product_number'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      priceTiyin: json['price_tiyin'] as int,
      stockQty: json['stock_qty'] as int? ?? -1,
      category: json['category'] as String?,
      tags: (json['tags'] as List?)?.cast<String>() ?? const [],
      photoUrls: (json['photo_urls'] as List?)?.cast<String>() ?? const [],
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'business_id': businessId,
        'product_number': productNumber,
        'name': name,
        'description': description,
        'price_tiyin': priceTiyin,
        'stock_qty': stockQty,
        'category': category,
        'tags': tags,
        'photo_urls': photoUrls,
        'is_active': isActive,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  Product copyWith({
    String? id,
    String? businessId,
    String? productNumber,
    String? name,
    String? description,
    int? priceTiyin,
    int? stockQty,
    String? category,
    List<String>? tags,
    List<String>? photoUrls,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      businessId: businessId ?? this.businessId,
      productNumber: productNumber ?? this.productNumber,
      name: name ?? this.name,
      description: description ?? this.description,
      priceTiyin: priceTiyin ?? this.priceTiyin,
      stockQty: stockQty ?? this.stockQty,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      photoUrls: photoUrls ?? this.photoUrls,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
