import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets.dart';
import '../catalog/catalog_providers.dart';
import 'design_canvas.dart';
import 'design_models.dart';
import 'designer_controller.dart';
import 'diy_repository.dart';

/// Loads the project + design elements, then hands over to the editor.
class DesignerScreen extends ConsumerWidget {
  const DesignerScreen({super.key, required this.projectId});
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(designBootstrapProvider(projectId));
    return boot.when(
      loading: () => Scaffold(
          appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorRetry(
            error: e, onRetry: () => ref.invalidate(designBootstrapProvider(projectId))),
      ),
      data: (b) => _EditorLoader(bootstrap: b),
    );
  }
}

class _EditorLoader extends ConsumerStatefulWidget {
  const _EditorLoader({required this.bootstrap});
  final DesignBootstrap bootstrap;

  @override
  ConsumerState<_EditorLoader> createState() => _EditorLoaderState();
}

class _EditorLoaderState extends ConsumerState<_EditorLoader> {
  @override
  void initState() {
    super.initState();
    // Providers must not be modified during build/initState synchronously.
    Future.microtask(() => ref.read(designerProvider.notifier).init(widget.bootstrap));
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(designerProvider.select((s) => s.ready));
    if (!ready) {
      return Scaffold(
          appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    return _Editor(elements: widget.bootstrap.elements);
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.elements});
  final List<DesignElement> elements;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _exportKey = GlobalKey();

  Future<Uint8List?> _captureThumbnail() async {
    try {
      final boundary = _exportKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final canvas = ref.read(designerProvider).canvas;
      // 600px wide, matching the web's server-rendered thumbnails.
      final image = await boundary.toImage(pixelRatio: 600 / canvas.width);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (_) {
      return null; // saving the design matters more than the thumbnail
    }
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final png = await _captureThumbnail();
      await ref.read(designerProvider.notifier).save(thumbnailPng: png);
      messenger.showSnackBar(const SnackBar(content: Text('Design saved')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(toApiException(e).message)));
    }
  }

  Future<void> _editDetails() async {
    final s = ref.read(designerProvider);
    final name = TextEditingController(text: s.name);
    final desc = TextEditingController(text: s.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Design details'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(
              controller: desc,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('OK')),
        ],
      ),
    );
    if (ok == true) {
      ref.read(designerProvider.notifier).setName(name.text);
      ref.read(designerProvider.notifier).setDescription(desc.text);
    }
    name.dispose();
    desc.dispose();
  }

  Future<bool> _confirmDiscard() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved changes to this design.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep editing')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Discard')),
        ],
      ),
    );
    return r ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(designerProvider);
    final c = ref.read(designerProvider.notifier);

    return PopScope(
      canPop: !s.dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = GoRouter.of(context);
        if (await _confirmDiscard()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: GestureDetector(
            onTap: _editDetails,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                  child: Text(s.name.isEmpty ? 'Untitled' : s.name,
                      overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 4),
              const Icon(Icons.edit_outlined, size: 16),
            ]),
          ),
          actions: [
            IconButton(
                tooltip: 'Undo',
                icon: const Icon(Icons.undo),
                onPressed: s.undo.isEmpty ? null : c.undo),
            IconButton(
                tooltip: 'Redo',
                icon: const Icon(Icons.redo),
                onPressed: s.redo.isEmpty ? null : c.redo),
            s.saving
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2)))
                : IconButton(
                    tooltip: 'Save',
                    icon: const Icon(Icons.save_outlined),
                    onPressed: _save),
          ],
        ),
        body: Column(
          children: [
            _CanvasArea(exportKey: _exportKey),
            _Toolbar(),
            const Divider(height: 1),
            Expanded(
              child: DefaultTabController(
                length: 3,
                child: Column(
                  children: [
                    const TabBar(tabs: [
                      Tab(text: 'Elements'),
                      Tab(text: 'Style'),
                      Tab(text: 'Fabric'),
                    ]),
                    Expanded(
                      child: TabBarView(children: [
                        _ElementsTab(elements: widget.elements),
                        const _StyleTab(),
                        const _FabricTab(),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CanvasArea extends ConsumerWidget {
  const _CanvasArea({required this.exportKey});
  final GlobalKey exportKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(designerProvider);
    final c = ref.read(designerProvider.notifier);
    return Container(
      color: Colors.black12,
      padding: const EdgeInsets.all(8),
      child: AspectRatio(
        aspectRatio: s.canvas.width / s.canvas.height,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: Colors.black26)),
          child: FittedBox(
            fit: BoxFit.contain,
            // Everything inside is in logical canvas units, so pointer
            // positions below are already in design coordinates.
            child: SizedBox(
              width: s.canvas.width,
              height: s.canvas.height,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => c.pointerDown(e.localPosition),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: (d) => c.scaleStart(d.localFocalPoint),
                  onScaleUpdate: (d) =>
                      c.scaleUpdate(d.localFocalPoint, d.scale, d.rotation),
                  onScaleEnd: (_) => c.scaleEnd(),
                  child: Stack(
                    children: [
                      RepaintBoundary(
                        key: exportKey,
                        child: DesignCanvasContent(
                          shapes: s.shapes,
                          fabricImage: s.fabricImage,
                          size: s.canvas,
                        ),
                      ),
                      DesignOverlay(
                          selected: s.selected, grid: s.grid, size: s.canvas),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Toolbar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(designerProvider);
    final c = ref.read(designerProvider.notifier);
    final hasSel = s.selected != null && !s.locked;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          IconButton(
              tooltip: 'Grid & snap',
              isSelected: s.grid,
              icon: const Icon(Icons.grid_on),
              onPressed: c.toggleGrid),
          IconButton(
              tooltip: s.locked ? 'Unlock' : 'Lock design',
              icon: Icon(s.locked ? Icons.lock : Icons.lock_open),
              onPressed: c.toggleLocked),
          IconButton(
              tooltip: 'Favourite',
              icon: Icon(s.favorite ? Icons.star : Icons.star_border),
              onPressed: c.toggleFavorite),
          const SizedBox(height: 24, child: VerticalDivider()),
          IconButton(
              tooltip: 'Duplicate',
              icon: const Icon(Icons.copy),
              onPressed: hasSel ? c.duplicateSelected : null),
          IconButton(
              tooltip: 'Bring to front',
              icon: const Icon(Icons.flip_to_front),
              onPressed: hasSel ? c.bringToFront : null),
          IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: hasSel ? c.deleteSelected : null),
        ],
      ),
    );
  }
}

class _ElementsTab extends ConsumerStatefulWidget {
  const _ElementsTab({required this.elements});
  final List<DesignElement> elements;

  @override
  ConsumerState<_ElementsTab> createState() => _ElementsTabState();
}

class _ElementsTabState extends ConsumerState<_ElementsTab> {
  String _query = '';
  String? _type;

  @override
  Widget build(BuildContext context) {
    final color = ref.watch(designerProvider.select((s) => s.color));
    final c = ref.read(designerProvider.notifier);
    final types = {for (final e in widget.elements) e.artType}.toList()..sort();
    final q = _query.toLowerCase();
    final shown = widget.elements
        .where((e) =>
            (_type == null || e.artType == _type) &&
            (q.isEmpty || e.name.toLowerCase().contains(q) || e.artType.toLowerCase().contains(q)))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: TextField(
            decoration: const InputDecoration(
              isDense: true,
              prefixIcon: Icon(Icons.search),
              hintText: 'Search elements',
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        if (types.length > 1)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                for (final t in types)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(t),
                      selected: _type == t,
                      onSelected: (on) => setState(() => _type = on ? t : null),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: shown.isEmpty
              ? const Center(child: Text('No elements'))
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 90, mainAxisSpacing: 8, crossAxisSpacing: 8),
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final e = shown[i];
                    return InkWell(
                      onTap: () => c.addElement(e),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                            border: Border.all(color: Colors.black12),
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.white),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: ShapePreview(image: e.image, color: color),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class ShapePreview extends StatelessWidget {
  const ShapePreview({super.key, required this.image, required this.color});
  final String image;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: ShapeViewBox(
            shape: PlacedShape(
                id: 'preview',
                name: '',
                artType: '',
                image: image,
                x: 0,
                y: 0,
                width: 1,
                height: 1,
                rotation: 0,
                color: color)),
      ),
    ]);
  }
}

/// Tinted image without absolute positioning, for palette thumbnails.
class ShapeViewBox extends StatelessWidget {
  const ShapeViewBox({super.key, required this.shape});
  final PlacedShape shape;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) => SizedBox(
        width: box.maxWidth,
        height: box.maxHeight,
        child: Stack(
          children: [
            ShapeView(
              shape: shape.copyWith(width: box.maxWidth, height: box.maxHeight),
            ),
          ],
        ),
      ),
    );
  }
}

class _StyleTab extends ConsumerWidget {
  const _StyleTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(designerProvider);
    final c = ref.read(designerProvider.notifier);
    final sel = s.selected;
    final active = sel?.color ?? s.color;

    double normRot(double r) => ((r + 180) % 360 + 360) % 360 - 180;

    Widget slider(String label, double value, double min, double max, void Function(double) onChanged,
        {VoidCallback? onStart, String? text}) {
      return Row(children: [
        SizedBox(width: 64, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChangeStart: onStart == null ? null : (_) => onStart(),
            onChanged: s.locked ? null : onChanged,
          ),
        ),
        SizedBox(width: 44, child: Text(text ?? value.round().toString())),
      ]);
    }

    final crop = sel?.crop ?? const CropInsets();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text(sel == null ? 'Colour for new elements' : 'Colour',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final col in kPalette)
              GestureDetector(
                onTap: () => c.setColor(col),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: col,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: col == active
                          ? Theme.of(context).colorScheme.primary
                          : Colors.black26,
                      width: col == active ? 3 : 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (sel == null)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text('Tap an element on the canvas to move it (drag), resize and rotate it (pinch / twist).'),
          )
        else ...[
          const Divider(height: 24),
          slider('Size', sel.width, 20, s.canvas.width, c.setSize, onStart: c.beginEdit),
          slider('Rotate', normRot(sel.rotation), -180, 180, c.setRotation,
              onStart: c.beginEdit, text: '${normRot(sel.rotation).round()}°'),
          const Divider(height: 24),
          Text('Crop (%)', style: Theme.of(context).textTheme.titleSmall),
          slider('Top', crop.top, 0, 80,
              (v) => c.setCrop(crop.copyWith(top: v), record: false), onStart: c.beginEdit),
          slider('Right', crop.right, 0, 80,
              (v) => c.setCrop(crop.copyWith(right: v), record: false), onStart: c.beginEdit),
          slider('Bottom', crop.bottom, 0, 80,
              (v) => c.setCrop(crop.copyWith(bottom: v), record: false), onStart: c.beginEdit),
          slider('Left', crop.left, 0, 80,
              (v) => c.setCrop(crop.copyWith(left: v), record: false), onStart: c.beginEdit),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: s.locked ? null : () => c.setCrop(const CropInsets()),
                child: const Text('Reset crop')),
          ),
        ],
      ],
    );
  }
}

class _FabricTab extends ConsumerWidget {
  const _FabricTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(designerProvider);
    final c = ref.read(designerProvider.notifier);
    final products = ref.watch(productsProvider);
    return AsyncBody(
      value: products,
      onRetry: () => ref.invalidate(productsProvider),
      builder: (all) {
        final fabrics = all.where((p) => p.showInDiy && p.isActive).toList();
        if (fabrics.isEmpty) {
          return const Center(child: Text('No fabrics available for DIY'));
        }
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 110, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.8),
          itemCount: fabrics.length,
          itemBuilder: (_, i) {
            final p = fabrics[i];
            final selected = p.id == s.fabricProductId;
            return InkWell(
              onTap: () => c.setFabric(p.id, p.firstImage),
              child: Column(children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: selected
                              ? Theme.of(context).colorScheme.primary
                              : Colors.black12,
                          width: selected ? 3 : 1),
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
    );
  }
}
