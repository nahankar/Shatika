import '../catalog/catalog_models.dart';

class CartItem {
  const CartItem({
    required this.id,
    required this.product,
    required this.quantity,
    this.size,
    this.color,
  });

  final String id;
  final Product product;
  final int quantity;
  final String? size;
  final String? color;

  double get lineTotal => product.price * quantity;

  /// Returns null when the referenced product was deleted (populate yields null).
  static CartItem? fromJson(Map<String, dynamic> j) {
    final p = j['product'];
    if (p is! Map<String, dynamic>) return null;
    return CartItem(
      id: (j['_id'] ?? '').toString(),
      product: Product.fromJson(p),
      quantity: (j['quantity'] as num?)?.toInt() ?? 1,
      size: j['size'] as String?,
      color: j['color'] as String?,
    );
  }
}
