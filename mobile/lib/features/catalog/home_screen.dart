import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets.dart';
import 'catalog_models.dart';
import 'catalog_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(homeSectionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Shatika')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(homeSectionsProvider.future),
        child: AsyncBody<List<HomeSection>>(
          value: sections,
          onRetry: () => ref.invalidate(homeSectionsProvider),
          builder: (all) {
            final cats = all.where((s) => s.type == 'category').toList();
            final arts = all.where((s) => s.type == 'art').toList();
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Wearable Art - Made by Hand',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  'Handcrafted sarees, blouses and ethnic wear. Each piece tells a story of tradition and craftsmanship.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    ref.read(filtersProvider.notifier).clear();
                    context.go('/products');
                  },
                  child: const Text('Shop now'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => context.go('/diy'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48)),
                  child: const Text('Design it yourself'),
                ),
                if (cats.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text('Categories', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  _SectionGrid(
                    sections: cats,
                    onTap: (s) {
                      ref.read(filtersProvider.notifier).onlyCategory(s.name);
                      context.go('/products');
                    },
                  ),
                ],
                if (arts.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text('Arts', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  _SectionGrid(
                    sections: arts,
                    onTap: (s) {
                      ref.read(filtersProvider.notifier).onlyArt(s.name);
                      context.go('/products');
                    },
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionGrid extends StatelessWidget {
  const _SectionGrid({required this.sections, required this.onTap});
  final List<HomeSection> sections;
  final void Function(HomeSection) onTap;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.4,
      children: [
        for (final s in sections)
          InkWell(
            onTap: () => onTap(s),
            borderRadius: BorderRadius.circular(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetImage(s.image),
                  const ColoredBox(color: Color(0x66000000)),
                  Center(
                    child: Text(s.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
