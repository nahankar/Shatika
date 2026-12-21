import 'package:flutter_test/flutter_test.dart';
import 'package:shatika_mobile/core/image_url.dart';
import 'package:shatika_mobile/features/cart/cart_models.dart';
import 'package:shatika_mobile/features/catalog/catalog_models.dart';

void main() {
  final productJson = {
    '_id': 'p1',
    'name': 'Kalamkari Saree',
    'description': 'Hand painted',
    'price': 4500,
    'images': ['http://example.com/uploads/a.jpg'],
    'tags': ['silk'],
    'category': {'_id': 'c1', 'name': 'Sarees'},
    'material': {'_id': 'm1', 'name': 'Silk'},
    'art': 'a1', // unpopulated id form
  };

  test('Product.fromJson handles populated and bare refs', () {
    final p = Product.fromJson(productJson);
    expect(p.category?.name, 'Sarees');
    expect(p.art?.id, 'a1');
    expect(p.isActive, true); // default when absent
    expect(p.price, 4500);
  });

  test('filters match by name, price and query', () {
    final p = Product.fromJson(productJson);
    expect(const ProductFilters(categories: {'Sarees'}).matches(p), true);
    expect(const ProductFilters(categories: {'Blouses'}).matches(p), false);
    expect(const ProductFilters(priceRange: (min: 0, max: 1000)).matches(p), false);
    expect(const ProductFilters(query: 'kalamkari').matches(p), true);
  });

  test('CartItem.fromJson skips items whose product was deleted', () {
    expect(CartItem.fromJson({'_id': 'x', 'product': null, 'quantity': 1}), isNull);
    final item = CartItem.fromJson(
        {'_id': 'x', 'product': productJson, 'quantity': 2})!;
    expect(item.lineTotal, 9000);
  });

  test('normalizeImageUrl upgrades remote http but not local', () {
    expect(normalizeImageUrl('http://shatika.com/a.jpg'), 'https://shatika.com/a.jpg');
    expect(normalizeImageUrl('http://10.0.2.2:5001/a.jpg'), 'http://10.0.2.2:5001/a.jpg');
  });
}
