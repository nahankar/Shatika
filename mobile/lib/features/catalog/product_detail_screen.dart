import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../cart/cart_controller.dart';
import '../favorites/favorites_controller.dart';
import 'catalog_models.dart';
import 'catalog_providers.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({super.key, required this.productId});
  final String productId;

  @override
  ConsumerState<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _quantity = 1;
  bool _adding = false;

  Future<void> _share(Product p) {
    final url = '${Env.webBaseUrl}/products/${p.id}';
    return SharePlus.instance.share(ShareParams(
      title: p.name,
      text: 'Check out ${p.name} on Shatika!\n\nPrice: ${rupees(p.price)}\n\n$url',
    ));
  }

  Future<void> _addToCart(Product p) async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) {
      context.push('/login?from=${Uri.encodeComponent('/products/${p.id}')}');
      return;
    }
    setState(() => _adding = true);
    try {
      await ref.read(cartControllerProvider.notifier).add(p.id, _quantity);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Added to cart'),
          action: SnackBarAction(label: 'View', onPressed: () => context.go('/cart')),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(toApiException(e).message)));
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(productProvider(widget.productId));
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (async.hasValue)
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () => _share(async.requireValue),
            ),
          if (async.hasValue)
            Consumer(builder: (context, ref, _) {
              final isFav =
                  ref.watch(favoriteIdsProvider).contains(widget.productId);
              return IconButton(
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border),
                onPressed: () => toggleFavorite(context, ref, widget.productId),
              );
            }),
        ],
      ),
      body: AsyncBody<Product>(
        value: async,
        onRetry: () => ref.invalidate(productProvider(widget.productId)),
        builder: (p) => ListView(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: p.images.isEmpty
                  ? const NetImage(null)
                  : PageView(children: [for (final i in p.images) NetImage(i)]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(rupees(p.price),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, children: [
                    if (p.category?.name.isNotEmpty ?? false)
                      Chip(label: Text(p.category!.name)),
                    if (p.material?.name.isNotEmpty ?? false)
                      Chip(label: Text(p.material!.name)),
                    if (p.art?.name.isNotEmpty ?? false)
                      Chip(label: Text(p.art!.name)),
                  ]),
                  const SizedBox(height: 12),
                  Text(p.description),
                  if (p.tags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 6, children: [
                      for (final t in p.tags)
                        Chip(
                            label: Text(t),
                            visualDensity: VisualDensity.compact),
                    ]),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      IconButton.outlined(
                        icon: const Icon(Icons.remove),
                        onPressed:
                            _quantity > 1 ? () => setState(() => _quantity--) : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text('$_quantity',
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                      IconButton.outlined(
                        icon: const Icon(Icons.add),
                        onPressed: () => setState(() => _quantity++),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _adding ? null : () => _addToCart(p),
                          icon: const Icon(Icons.shopping_cart_outlined),
                          label: const Text('Add to cart'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
