import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/image_url.dart';
import 'design_models.dart';

/// Pure renderer for a design: fabric background + tinted shapes in logical
/// canvas coordinates. Used by the editor (inside a FittedBox) and for export.
class DesignCanvasContent extends StatelessWidget {
  const DesignCanvasContent({
    super.key,
    required this.shapes,
    required this.fabricImage,
    required this.size,
  });

  final List<PlacedShape> shapes;
  final String? fabricImage;
  final Size size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size.width,
      height: size.height,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: fabricImage == null || fabricImage!.isEmpty
                  ? const ColoredBox(color: Color(0xFFF2F2F2))
                  : CachedNetworkImage(
                      imageUrl: normalizeImageUrl(fabricImage!),
                      fit: BoxFit.cover, // web: background-size: cover
                      errorWidget: (_, _, _) => const ColoredBox(color: Color(0xFFF2F2F2)),
                    ),
            ),
            for (final s in shapes) ShapeView(shape: s),
          ],
        ),
      ),
    );
  }
}

/// One tinted element: the image's alpha channel is used as a mask for [PlacedShape.color],
/// equivalent to the web's CSS mask-image on a coloured div.
class ShapeView extends StatelessWidget {
  const ShapeView({super.key, required this.shape});
  final PlacedShape shape;

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (shape.image == null || shape.image!.isEmpty) {
      body = ColoredBox(color: shape.color); // web fallback
    } else {
      body = ColorFiltered(
        colorFilter: ColorFilter.mode(shape.color, BlendMode.srcIn),
        child: CachedNetworkImage(
          imageUrl: normalizeImageUrl(shape.image!),
          fit: BoxFit.contain, // mask-size: contain
          errorWidget: (_, _, _) => const SizedBox.shrink(),
        ),
      );
    }
    final crop = shape.crop;
    if (crop != null && !crop.isNone) {
      body = ClipRect(clipper: _InsetClipper(crop), child: body);
    }
    return Positioned(
      left: shape.x,
      top: shape.y,
      width: shape.width,
      height: shape.height,
      child: Transform.rotate(angle: shape.rotation * math.pi / 180, child: body),
    );
  }
}

class _InsetClipper extends CustomClipper<Rect> {
  _InsetClipper(this.c);
  final CropInsets c;

  @override
  Rect getClip(Size s) => Rect.fromLTRB(
        s.width * c.left / 100,
        s.height * c.top / 100,
        s.width - s.width * c.right / 100,
        s.height - s.height * c.bottom / 100,
      );

  @override
  bool shouldReclip(_InsetClipper old) => old.c != c;
}

/// Selection outline + grid, drawn above (and excluded from) the exported image.
class DesignOverlay extends StatelessWidget {
  const DesignOverlay({super.key, required this.selected, required this.grid, required this.size});
  final PlacedShape? selected;
  final bool grid;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return IgnorePointer(
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: Stack(
          children: [
            if (grid) Positioned.fill(child: CustomPaint(painter: _GridPainter())),
            if (selected != null)
              Positioned(
                left: selected!.x,
                top: selected!.y,
                width: selected!.width,
                height: selected!.height,
                child: Transform.rotate(
                  angle: selected!.rotation * math.pi / 180,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: color, width: 3),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xB3DDDDDD)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += kGridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (var y = 0.0; y <= size.height; y += kGridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
