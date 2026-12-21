/// A populated reference ({_id, name}) or a bare id string, as the API returns
/// either depending on the endpoint.
class NamedRef {
  const NamedRef(this.id, this.name);
  final String id;
  final String name;

  static NamedRef? from(Object? v) {
    if (v is Map) {
      return NamedRef((v['_id'] ?? '').toString(), (v['name'] ?? '').toString());
    }
    if (v is String) return NamedRef(v, '');
    return null;
  }
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.images,
    required this.tags,
    required this.stock,
    required this.isActive,
    required this.showInDiy,
    this.category,
    this.material,
    this.art,
  });

  final String id;
  final String name;
  final String description;
  final double price;
  final List<String> images;
  final List<String> tags;
  final int stock;
  final bool isActive;
  final bool showInDiy;
  final NamedRef? category;
  final NamedRef? material;
  final NamedRef? art;

  String? get firstImage => images.isEmpty ? null : images.first;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: (j['_id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        price: (j['price'] as num?)?.toDouble() ?? 0,
        images: ((j['images'] as List?) ?? const []).map((e) => e.toString()).toList(),
        tags: ((j['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
        stock: (j['stock'] as num?)?.toInt() ?? 0,
        isActive: j['isActive'] as bool? ?? true,
        showInDiy: j['showInDIY'] as bool? ?? false,
        category: NamedRef.from(j['category']),
        material: NamedRef.from(j['material']),
        art: NamedRef.from(j['art']),
      );
}

class HomeSection {
  const HomeSection({
    required this.id,
    required this.type,
    required this.name,
    required this.displayOrder,
    required this.image,
    required this.isActive,
  });

  final String id;
  final String type; // 'category' | 'art'
  final String name;
  final int displayOrder;
  final String image;
  final bool isActive;

  factory HomeSection.fromJson(Map<String, dynamic> j) => HomeSection(
        id: (j['_id'] ?? '').toString(),
        type: (j['type'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        displayOrder: (j['displayOrder'] as num?)?.toInt() ?? 0,
        image: (j['image'] ?? '').toString(),
        isActive: j['isActive'] as bool? ?? true,
      );
}

/// Filters use names (not ids) to match the web app and the home sections,
/// which only carry the category/art name.
class ProductFilters {
  const ProductFilters({
    this.categories = const {},
    this.materials = const {},
    this.arts = const {},
    this.priceRange,
    this.query = '',
  });

  static const maxPrice = 50000.0;

  final Set<String> categories;
  final Set<String> materials;
  final Set<String> arts;
  final ({double min, double max})? priceRange;
  final String query;

  bool get isEmpty =>
      categories.isEmpty &&
      materials.isEmpty &&
      arts.isEmpty &&
      priceRange == null &&
      query.isEmpty;

  int get activeCount =>
      (categories.isEmpty ? 0 : 1) +
      (materials.isEmpty ? 0 : 1) +
      (arts.isEmpty ? 0 : 1) +
      (priceRange == null ? 0 : 1);

  ProductFilters copyWith({
    Set<String>? categories,
    Set<String>? materials,
    Set<String>? arts,
    ({double min, double max})? priceRange,
    bool clearPrice = false,
    String? query,
  }) =>
      ProductFilters(
        categories: categories ?? this.categories,
        materials: materials ?? this.materials,
        arts: arts ?? this.arts,
        priceRange: clearPrice ? null : (priceRange ?? this.priceRange),
        query: query ?? this.query,
      );

  bool matches(Product p) {
    if (categories.isNotEmpty && !categories.contains(p.category?.name)) return false;
    if (materials.isNotEmpty && !materials.contains(p.material?.name)) return false;
    if (arts.isNotEmpty && !arts.contains(p.art?.name)) return false;
    final r = priceRange;
    if (r != null && (p.price < r.min || p.price > r.max)) return false;
    if (query.isNotEmpty) {
      final q = query.toLowerCase();
      final hay = '${p.name} ${p.description} ${p.tags.join(' ')}'.toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }
}
