import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/widgets.dart';
import 'catalog_models.dart';
import 'catalog_providers.dart';

Future<void> showFilterSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, controller) => _FilterSheet(scroll: controller),
    ),
  );
}

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet({required this.scroll});
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(filtersProvider);
    final notifier = ref.read(filtersProvider.notifier);

    Widget chips(String title, AsyncValue<List<NamedRef>> opts, Set<String> selected,
        void Function(Set<String>) onChange) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          opts.when(
            data: (list) => Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final o in list)
                  FilterChip(
                    label: Text(o.name),
                    selected: selected.contains(o.name),
                    onSelected: (on) {
                      final next = {...selected};
                      on ? next.add(o.name) : next.remove(o.name);
                      onChange(next);
                    },
                  ),
              ],
            ),
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text(toApiException(e).message),
          ),
          const SizedBox(height: 20),
        ],
      );
    }

    final range = f.priceRange ?? (min: 0.0, max: ProductFilters.maxPrice);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text('Filters', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              TextButton(onPressed: notifier.clear, child: const Text('Clear all')),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              chips('Categories', ref.watch(categoriesProvider), f.categories,
                  (s) => notifier.set(f.copyWith(categories: s))),
              chips('Materials', ref.watch(materialsProvider), f.materials,
                  (s) => notifier.set(f.copyWith(materials: s))),
              chips('Arts', ref.watch(artsProvider), f.arts,
                  (s) => notifier.set(f.copyWith(arts: s))),
              Text('Price range', style: Theme.of(context).textTheme.titleMedium),
              RangeSlider(
                values: RangeValues(range.min, range.max),
                min: 0,
                max: ProductFilters.maxPrice,
                divisions: 50,
                labels: RangeLabels(rupees(range.min), rupees(range.max)),
                onChanged: (v) {
                  final isFull = v.start == 0 && v.end == ProductFilters.maxPrice;
                  notifier.set(isFull
                      ? f.copyWith(clearPrice: true)
                      : f.copyWith(priceRange: (min: v.start, max: v.end)));
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(rupees(range.min)), Text(rupees(range.max))],
              ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Show results'),
            ),
          ),
        ),
      ],
    );
  }
}
