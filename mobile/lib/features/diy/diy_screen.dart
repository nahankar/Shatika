import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets.dart';
import 'diy_repository.dart';

/// "My designs": saved projects, with create / open / delete.
class DiyScreen extends ConsumerWidget {
  const DiyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(diyProjectsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Design it yourself')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/diy/new'),
        icon: const Icon(Icons.add),
        label: const Text('New design'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(diyProjectsProvider.future),
        child: AsyncBody<List<ProjectSummary>>(
          value: projects,
          onRetry: () => ref.invalidate(diyProjectsProvider),
          builder: (items) {
            if (items.isEmpty) {
              return ListView(children: const [
                SizedBox(height: 120),
                Center(child: Text('No saved designs yet. Tap New design to start.')),
              ]);
            }
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.9),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final p = items[i];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push('/diy/design/${p.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: SizedBox.expand(child: NetImage(p.thumbnail))),
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Row(children: [
                            Expanded(
                                child: Text(p.name,
                                    maxLines: 1, overflow: TextOverflow.ellipsis)),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _confirmDelete(context, ref, p),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, ProjectSummary p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete design?'),
        content: Text('"${p.name}" will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(diyRepositoryProvider).delete(p.id);
      ref.invalidate(diyProjectsProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(toApiException(e).message)));
      }
    }
  }
}
