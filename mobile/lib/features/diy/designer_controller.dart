import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'design_models.dart';
import 'diy_repository.dart';

const kPalette = <Color>[
  Color(0xFFFF0000), Color(0xFF00FF00), Color(0xFF0000FF), Color(0xFFFFFF00),
  Color(0xFFFF00FF), Color(0xFF00FFFF), Color(0xFF000000), Color(0xFFFFFFFF),
  Color(0xFF808080), Color(0xFFC0C0C0), Color(0xFF800000), Color(0xFF008000),
  Color(0xFF000080), Color(0xFF808000), Color(0xFF800080), Color(0xFF008080),
  Color(0xFFFFA500), Color(0xFFA52A2A), Color(0xFFFFB6C1), Color(0xFF98FB98),
  Color(0xFF4B0082), Color(0xFFFF4500), Color(0xFFDA70D6), Color(0xFFFA8072),
  Color(0xFF20B2AA), Color(0xFF87CEEB), Color(0xFF778899), Color(0xFFB8860B),
  Color(0xFFFF69B4), Color(0xFFCD853F), Color(0xFF8B4513), Color(0xFFDEB887),
  Color(0xFF556B2F), Color(0xFF483D8B), Color(0xFF008B8B), Color(0xFF9932CC),
];

class DesignerState {
  const DesignerState({
    this.projectId = '',
    this.name = '',
    this.description = '',
    this.shapes = const [],
    this.selectedId,
    this.fabricImage,
    this.fabricProductId,
    this.originalFabricProductId,
    this.canvas = kDefaultCanvas,
    this.grid = false,
    this.locked = false,
    this.favorite = false,
    this.color = const Color(0xFF666666),
    this.undo = const [],
    this.redo = const [],
    this.dirty = false,
    this.saving = false,
    this.ready = false,
  });

  final String projectId, name, description;
  final List<PlacedShape> shapes;
  final String? selectedId;
  final String? fabricImage;
  final String? fabricProductId;
  final String? originalFabricProductId;
  final Size canvas;
  final bool grid, locked, favorite;
  final Color color;
  final List<List<PlacedShape>> undo, redo;
  final bool dirty, saving, ready;

  PlacedShape? get selected {
    for (final s in shapes) {
      if (s.id == selectedId) return s;
    }
    return null;
  }

  DesignerState copyWith({
    String? name,
    String? description,
    List<PlacedShape>? shapes,
    String? Function()? selectedId,
    String? Function()? fabricImage,
    String? Function()? fabricProductId,
    bool? grid,
    bool? locked,
    bool? favorite,
    Color? color,
    List<List<PlacedShape>>? undo,
    List<List<PlacedShape>>? redo,
    bool? dirty,
    bool? saving,
  }) =>
      DesignerState(
        projectId: projectId,
        name: name ?? this.name,
        description: description ?? this.description,
        shapes: shapes ?? this.shapes,
        selectedId: selectedId != null ? selectedId() : this.selectedId,
        fabricImage: fabricImage != null ? fabricImage() : this.fabricImage,
        fabricProductId: fabricProductId != null ? fabricProductId() : this.fabricProductId,
        originalFabricProductId: originalFabricProductId,
        canvas: canvas,
        grid: grid ?? this.grid,
        locked: locked ?? this.locked,
        favorite: favorite ?? this.favorite,
        color: color ?? this.color,
        undo: undo ?? this.undo,
        redo: redo ?? this.redo,
        dirty: dirty ?? this.dirty,
        saving: saving ?? this.saving,
        ready: ready,
      );
}

class DesignerController extends Notifier<DesignerState> {
  static const _maxHistory = 50;

  // In-flight gesture bookkeeping (not part of observable state).
  PlacedShape? _gestureStart;
  Offset _gestureFocalStart = Offset.zero;
  bool _gestureRecorded = false;

  @override
  DesignerState build() => const DesignerState();

  void init(DesignBootstrap b) {
    state = DesignerState(
      projectId: b.projectId,
      name: b.name,
      description: b.description,
      shapes: b.document.shapes,
      fabricImage: b.fabricImage,
      fabricProductId: b.fabricProductId,
      originalFabricProductId: b.fabricProductId,
      canvas: b.document.canvas,
      locked: b.document.isLocked,
      favorite: b.document.isFavorite,
      ready: true,
    );
  }

  // ---- history -----------------------------------------------------------
  void _pushHistory() {
    final undo = [...state.undo, state.shapes];
    if (undo.length > _maxHistory) undo.removeAt(0);
    state = state.copyWith(undo: undo, redo: const [], dirty: true);
  }

  void undo() {
    if (state.undo.isEmpty) return;
    final undo = [...state.undo];
    final prev = undo.removeLast();
    state = state.copyWith(
      undo: undo,
      redo: [...state.redo, state.shapes],
      shapes: prev,
      selectedId: () => prev.any((s) => s.id == state.selectedId) ? state.selectedId : null,
      dirty: true,
    );
  }

  void redo() {
    if (state.redo.isEmpty) return;
    final redo = [...state.redo];
    final next = redo.removeLast();
    state = state.copyWith(
      redo: redo,
      undo: [...state.undo, state.shapes],
      shapes: next,
      selectedId: () => next.any((s) => s.id == state.selectedId) ? state.selectedId : null,
      dirty: true,
    );
  }

  // ---- simple setters ----------------------------------------------------
  void setName(String v) => state = state.copyWith(name: v, dirty: true);
  void setDescription(String v) => state = state.copyWith(description: v, dirty: true);
  void toggleGrid() => state = state.copyWith(grid: !state.grid);
  void toggleLocked() => state = state.copyWith(locked: !state.locked, dirty: true);
  void toggleFavorite() => state = state.copyWith(favorite: !state.favorite, dirty: true);
  void select(String? id) => state = state.copyWith(selectedId: () => id);

  void setFabric(String productId, String? image) => state = state.copyWith(
        fabricProductId: () => productId,
        fabricImage: () => image,
        dirty: true,
      );

  /// Sets the active colour and recolours the selected shape (if any).
  void setColor(Color c) {
    final sel = state.selected;
    if (sel == null || state.locked) {
      state = state.copyWith(color: c);
      return;
    }
    _pushHistory();
    state = state.copyWith(color: c, shapes: _replace(sel.id, (s) => s.copyWith(color: c)));
  }

  List<PlacedShape> _replace(String id, PlacedShape Function(PlacedShape) f) =>
      [for (final s in state.shapes) s.id == id ? f(s) : s];

  // ---- shape operations --------------------------------------------------
  void addElement(DesignElement e, {double size = 160}) {
    if (state.locked) return;
    _pushHistory();
    final c = state.canvas;
    final stamp = '${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(1 << 30).toRadixString(36)}';
    // Slightly offset each new shape so stacked adds stay visible.
    final off = (state.shapes.length % 5) * 12.0;
    final shape = PlacedShape(
      id: '${e.id}-$stamp',
      name: e.name,
      artType: e.artType,
      image: e.image,
      x: (c.width - size) / 2 + off,
      y: (c.height - size) / 2 + off,
      width: size,
      height: size,
      rotation: 0,
      color: state.color,
    );
    state = state.copyWith(shapes: [...state.shapes, shape], selectedId: () => shape.id);
  }

  void deleteSelected() {
    final sel = state.selected;
    if (sel == null || state.locked) return;
    _pushHistory();
    state = state.copyWith(
      shapes: state.shapes.where((s) => s.id != sel.id).toList(),
      selectedId: () => null,
    );
  }

  void duplicateSelected() {
    final sel = state.selected;
    if (sel == null || state.locked) return;
    _pushHistory();
    final stamp = '${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(1 << 30).toRadixString(36)}';
    final copy = sel.copyWith(id: '${sel.elementId}-$stamp', x: sel.x + 24, y: sel.y + 24);
    state = state.copyWith(shapes: [...state.shapes, copy], selectedId: () => copy.id);
  }

  void bringToFront() {
    final sel = state.selected;
    if (sel == null || state.locked) return;
    _pushHistory();
    state = state.copyWith(shapes: [...state.shapes.where((s) => s.id != sel.id), sel]);
  }

  void setCrop(CropInsets crop, {bool record = true}) {
    final sel = state.selected;
    if (sel == null || state.locked) return;
    if (record) _pushHistory();
    state = state.copyWith(shapes: _replace(sel.id, (s) => s.copyWith(crop: crop)), dirty: true);
  }

  /// Slider-driven size (keeps aspect ratio, scales about the centre).
  void setSize(double width, {bool record = false}) {
    final sel = state.selected;
    if (sel == null || state.locked) return;
    if (record) _pushHistory();
    final w = width.clamp(20.0, 2000.0);
    final h = sel.height * (w / sel.width);
    final c = sel.center;
    state = state.copyWith(
        shapes: _replace(sel.id, (s) => s.copyWith(x: c.dx - w / 2, y: c.dy - h / 2, width: w, height: h)),
        dirty: true);
  }

  void setRotation(double degrees) {
    final sel = state.selected;
    if (sel == null || state.locked) return;
    state = state.copyWith(shapes: _replace(sel.id, (s) => s.copyWith(rotation: degrees)), dirty: true);
  }

  /// Call once before a slider drag so the whole drag is one undo step.
  void beginEdit() {
    if (state.selected != null && !state.locked) _pushHistory();
  }

  // ---- touch gestures (coordinates are in logical canvas space) ----------
  /// Pointer down: selects the topmost shape under [p] (or clears selection).
  void pointerDown(Offset p) {
    PlacedShape? hit;
    for (final s in state.shapes.reversed) {
      if (s.hits(p)) {
        hit = s;
        break;
      }
    }
    // Keep the selection if the touch lands inside the selected shape.
    final sel = state.selected;
    if (sel != null && sel.hits(p)) hit = sel;
    state = state.copyWith(selectedId: () => hit?.id);
    _gestureStart = hit;
    _gestureRecorded = false;
  }

  void scaleStart(Offset focal) {
    _gestureFocalStart = focal;
  }

  void scaleUpdate(Offset focal, double scale, double rotationRadians) {
    final start = _gestureStart;
    if (start == null || state.locked) return;
    if (!_gestureRecorded) {
      _pushHistory();
      _gestureRecorded = true;
    }
    final w = (start.width * scale).clamp(20.0, 2000.0);
    final h = start.height * (w / start.width);
    final c = start.center + (focal - _gestureFocalStart);
    state = state.copyWith(
      shapes: _replace(
        start.id,
        (s) => s.copyWith(
          x: c.dx - w / 2,
          y: c.dy - h / 2,
          width: w,
          height: h,
          rotation: start.rotation + rotationRadians * 180 / math.pi,
        ),
      ),
    );
  }

  void scaleEnd() {
    final start = _gestureStart;
    if (start != null && state.grid && _gestureRecorded) {
      final sel = state.shapes.firstWhere((s) => s.id == start.id, orElse: () => start);
      double snap(double v) => (v / kGridSize).round() * kGridSize;
      state = state.copyWith(
          shapes: _replace(sel.id, (s) => s.copyWith(x: snap(s.x), y: snap(s.y))));
    }
    _gestureStart = null;
  }

  // ---- persistence -------------------------------------------------------
  Future<void> save({Uint8List? thumbnailPng}) async {
    final s = state;
    state = s.copyWith(saving: true);
    try {
      final doc = DesignDocument(
        shapes: s.shapes,
        isLocked: s.locked,
        isFavorite: s.favorite,
        canvas: s.canvas,
      );
      await ref.read(diyRepositoryProvider).save(
            projectId: s.projectId,
            name: s.name.trim().isEmpty ? 'Untitled design' : s.name.trim(),
            description: s.description.trim().isEmpty ? 'No description' : s.description.trim(),
            designData: doc.encode(),
            selectedProductId: s.fabricProductId,
            thumbnailPng: thumbnailPng,
          );
      state = state.copyWith(saving: false, dirty: false);
      ref.invalidate(diyProjectsProvider);
    } catch (e) {
      state = state.copyWith(saving: false);
      throw toApiException(e);
    }
  }
}

final designerProvider =
    NotifierProvider.autoDispose<DesignerController, DesignerState>(DesignerController.new);
