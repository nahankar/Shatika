import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

/// Logical canvas used when a saved design does not declare its own size.
/// The web editor has no fixed canvas (it fills the browser window) and its
/// server-side thumbnail renderer assumes 600x400, so we pick a 3:2 space that
/// is large enough for typical web coordinates. See docs/DESIGNER.md.
const kDefaultCanvas = Size(900, 600);
const kGridSize = 20.0;

Color parseHexColor(String? hex, {Color fallback = const Color(0xFF666666)}) {
  if (hex == null) return fallback;
  var h = hex.trim().replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16);
  return v == null ? fallback : Color(v);
}

String colorToHex(Color c) {
  String two(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${two(c.r)}${two(c.g)}${two(c.b)}'.toUpperCase();
}

/// A design element from GET /design-elements: a mask image tinted with a colour.
class DesignElement {
  const DesignElement({
    required this.id,
    required this.name,
    required this.artType,
    required this.image,
  });
  final String id;
  final String name;
  final String artType;
  final String image;

  factory DesignElement.fromJson(Map<String, dynamic> j) => DesignElement(
        id: (j['_id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        artType: (j['artType'] ?? '').toString(),
        image: (j['image'] ?? '').toString(),
      );
}

/// Crop insets in percent of the shape box (same as the web's CSS clip-path inset).
class CropInsets {
  const CropInsets({this.top = 0, this.right = 0, this.bottom = 0, this.left = 0});
  final double top, right, bottom, left;

  bool get isNone => top == 0 && right == 0 && bottom == 0 && left == 0;

  CropInsets copyWith({double? top, double? right, double? bottom, double? left}) =>
      CropInsets(
        top: top ?? this.top,
        right: right ?? this.right,
        bottom: bottom ?? this.bottom,
        left: left ?? this.left,
      );

  Map<String, dynamic> toJson() =>
      {'top': top, 'right': right, 'bottom': bottom, 'left': left};

  static CropInsets? fromJson(Object? j) {
    if (j is! Map) return null;
    double n(Object? v) => (v as num?)?.toDouble() ?? 0;
    return CropInsets(
        top: n(j['top']), right: n(j['right']), bottom: n(j['bottom']), left: n(j['left']));
  }
}

/// One placed element. JSON shape is identical to the web's saved `designData.body[]`.
class PlacedShape {
  const PlacedShape({
    required this.id,
    required this.name,
    required this.artType,
    required this.image,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.rotation,
    required this.color,
    this.crop,
    this.isActive = true,
  });

  /// `<designElementId>-<timestamp>-<random>`, as on web.
  final String id;
  final String name;
  final String artType;
  final String? image;
  final double x, y, width, height;
  final double rotation; // degrees, clockwise (CSS rotate)
  final Color color;
  final CropInsets? crop;
  final bool isActive;

  String get elementId => id.split('-').first;
  Offset get center => Offset(x + width / 2, y + height / 2);

  PlacedShape copyWith({
    String? id,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    Color? color,
    CropInsets? crop,
  }) =>
      PlacedShape(
        id: id ?? this.id,
        name: name,
        artType: artType,
        image: image,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        height: height ?? this.height,
        rotation: rotation ?? this.rotation,
        color: color ?? this.color,
        crop: crop ?? this.crop,
        isActive: isActive,
      );

  /// True if [p] (canvas coordinates) falls inside this (possibly rotated) shape.
  bool hits(Offset p) {
    final d = p - center;
    final a = -rotation * math.pi / 180;
    final lx = d.dx * math.cos(a) - d.dy * math.sin(a);
    final ly = d.dx * math.sin(a) + d.dy * math.cos(a);
    return lx.abs() <= width / 2 && ly.abs() <= height / 2;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'artType': artType,
        'isActive': isActive,
        'image': image,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'rotation': rotation,
        'color': colorToHex(color),
        if (crop != null && !crop!.isNone) 'cropSettings': crop!.toJson(),
      };

  /// [elements] fills in `image` for designs saved by older web versions
  /// that did not persist it (the web restores it the same way, by element id).
  factory PlacedShape.fromJson(Map<String, dynamic> j, Map<String, DesignElement> elements) {
    final id = (j['id'] ?? '').toString();
    final element = elements[id.split('-').first];
    double n(Object? v, [double d = 0]) => (v as num?)?.toDouble() ?? d;
    return PlacedShape(
      id: id,
      name: (j['name'] ?? element?.name ?? '').toString(),
      artType: (j['artType'] ?? element?.artType ?? '').toString(),
      image: (j['image'] as String?)?.isNotEmpty == true
          ? j['image'] as String
          : element?.image,
      x: n(j['x']),
      y: n(j['y']),
      width: n(j['width'], 80),
      height: n(j['height'], 80),
      rotation: n(j['rotation']),
      color: parseHexColor(j['color'] as String?),
      crop: CropInsets.fromJson(j['cropSettings']),
      isActive: j['isActive'] as bool? ?? true,
    );
  }
}

/// The `designData` JSON string stored on a Project.
class DesignDocument {
  const DesignDocument({
    this.shapes = const [],
    this.isLocked = false,
    this.isFavorite = false,
    this.canvas = kDefaultCanvas,
  });
  final List<PlacedShape> shapes;
  final bool isLocked;
  final bool isFavorite;
  final Size canvas;

  /// Tolerant parse: empty/invalid input yields an empty design.
  factory DesignDocument.parse(String? raw, Map<String, DesignElement> elements) {
    if (raw == null || raw.trim().isEmpty) return const DesignDocument();
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return const DesignDocument();
      final body = (j['body'] as List?) ?? const [];
      final c = j['canvas'];
      final canvas = (c is Map && c['width'] is num && c['height'] is num)
          ? Size((c['width'] as num).toDouble(), (c['height'] as num).toDouble())
          : kDefaultCanvas;
      return DesignDocument(
        shapes: body
            .whereType<Map>()
            .map((m) => PlacedShape.fromJson(m.cast<String, dynamic>(), elements))
            .toList(),
        isLocked: j['isLocked'] as bool? ?? false,
        isFavorite: j['isFavorite'] as bool? ?? false,
        canvas: canvas,
      );
    } catch (_) {
      return const DesignDocument();
    }
  }

  /// Superset of the web format: `body`, `isLocked`, `isFavorite` as web, plus an
  /// additive `canvas` key the web ignores.
  String encode() => jsonEncode({
        'body': shapes.map((s) => s.toJson()).toList(),
        'isLocked': isLocked,
        'isFavorite': isFavorite,
        'canvas': {'width': canvas.width, 'height': canvas.height},
      });
}
