import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'catalog_models.dart';
import 'catalog_repository.dart';

final productsProvider = FutureProvider<List<Product>>(
    (ref) => ref.watch(catalogRepositoryProvider).products());

final productProvider = FutureProvider.family<Product, String>(
    (ref, id) => ref.watch(catalogRepositoryProvider).product(id));

final categoriesProvider = FutureProvider<List<NamedRef>>(
    (ref) => ref.watch(catalogRepositoryProvider).categories());

final materialsProvider = FutureProvider<List<NamedRef>>(
    (ref) => ref.watch(catalogRepositoryProvider).materials());

final artsProvider = FutureProvider<List<NamedRef>>(
    (ref) => ref.watch(catalogRepositoryProvider).arts());

final homeSectionsProvider = FutureProvider<List<HomeSection>>(
    (ref) => ref.watch(catalogRepositoryProvider).homeSections());

class FiltersNotifier extends Notifier<ProductFilters> {
  @override
  ProductFilters build() => const ProductFilters();

  void set(ProductFilters f) => state = f;
  void clear() => state = const ProductFilters();
  void setQuery(String q) => state = state.copyWith(query: q);

  /// Used by home-screen tiles: reset everything, then filter by one name.
  void onlyCategory(String name) => state = ProductFilters(categories: {name});
  void onlyArt(String name) => state = ProductFilters(arts: {name});
}

final filtersProvider =
    NotifierProvider<FiltersNotifier, ProductFilters>(FiltersNotifier.new);

final filteredProductsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final filters = ref.watch(filtersProvider);
  return ref
      .watch(productsProvider)
      .whenData((items) => items.where(filters.matches).toList());
});
