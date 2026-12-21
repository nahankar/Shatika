import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets.dart';
import '../catalog/catalog_models.dart';
import '../catalog/catalog_providers.dart';
import 'diy_repository.dart';

/// Step 1 of DIY (mirrors the web's AddProject): name it and pick a fabric.
class NewDesignScreen extends ConsumerStatefulWidget {
  const NewDesignScreen({super.key});

  @override
  ConsumerState<NewDesignScreen> createState() => _NewDesignScreenState();
}

class _NewDesignScreenState extends ConsumerState<NewDesignScreen> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  Product? _fabric;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty || _desc.text.trim().isEmpty) {
      setState(() => _error = 'Enter a name and description');
      return;
    }
    final f = _fabric;
    if (f == null) {
      setState(() => _error = 'Select a fabric');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await ref.read(diyRepositoryProvider).create(
            name: _name.text.trim(),
            description: _desc.text.trim(),
            fabricCategory: f.category?.id ?? 'Fabric',
            materialId: f.material?.id,
            materialName: f.material?.name,
            selectedProductId: f.id,
          );
      ref.invalidate(diyProjectsProvider);
      if (mounted) context.pushReplacement('/diy/design/$id');
    } catch (e) {
      if (mounted) setState(() => _error = toApiException(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('New design')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Design name')),
          const SizedBox(height: 12),
          TextField(
              controller: _desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 16),
          Text('Choose a fabric', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          AsyncBody<List<Product>>(
            value: products,
            onRetry: () => ref.invalidate(productsProvider),
            builder: (all) {
              final fabrics = all.where((p) => p.showInDiy && p.isActive).toList();
              if (fabrics.isEmpty) return const Text('No fabrics are available for DIY yet.');
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 120, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.8),
                itemCount: fabrics.length,
                itemBuilder: (_, i) {
                  final p = fabrics[i];
                  final sel = _fabric?.id == p.id;
                  return InkWell(
                    onTap: () => setState(() => _fabric = p),
                    child: Column(children: [
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: sel ? Theme.of(context).colorScheme.primary : Colors.black12,
                                width: sel ? 3 : 1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox.expand(child: NetImage(p.firstImage))),
                        ),
                      ),
                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall),
                    ]),
                  );
                },
              );
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(
              onPressed: _busy ? null : _create, child: const Text('Start designing')),
        ],
      ),
    );
  }
}
