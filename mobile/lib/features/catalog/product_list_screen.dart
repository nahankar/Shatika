import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets.dart';
import 'catalog_models.dart';
import 'catalog_providers.dart';
import 'filter_sheet.dart';
import 'product_card.dart';

class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen({super.key});

  @override
  ConsumerState<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends ConsumerState<ProductListScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(filtersProvider).query;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(filtersProvider);
    final products = ref.watch(filteredProductsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Products'),
        actions: [
          Badge(
            isLabelVisible: filters.activeCount > 0,
            label: Text('${filters.activeCount}'),
            child: IconButton(
              icon: const Icon(Icons.tune),
              onPressed: () => showFilterSheet(context),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: SearchBar(
              controller: _search,
              hintText: 'Search sarees, blouses...',
              leading: const Icon(Icons.search),
              onChanged: (q) => ref.read(filtersProvider.notifier).setQuery(q),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(productsProvider.future),
        child: AsyncBody<List<Product>>(
          value: products,
          onRetry: () => ref.invalidate(productsProvider),
          builder: (items) {
            if (items.isEmpty) {
              return ListView(children: [
                const SizedBox(height: 120),
                Center(
                  child: Column(children: [
                    const Text('No products match your filters.'),
                    if (!filters.isEmpty)
                      TextButton(
                        onPressed: () {
                          _search.clear();
                          ref.read(filtersProvider.notifier).clear();
                        },
                        child: const Text('Clear filters'),
                      ),
                  ]),
                ),
              ]);
            }
            return GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) => ProductCard(product: items[i]),
            );
          },
        ),
      ),
    );
  }
}
