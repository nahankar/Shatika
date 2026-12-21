import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shatika_mobile/features/diy/design_models.dart';
import 'package:shatika_mobile/features/diy/designer_controller.dart';
import 'package:shatika_mobile/features/diy/designer_screen.dart';
import 'package:shatika_mobile/features/diy/diy_repository.dart';

// A real designData string taken from the web app's MongoDB backup (note: no `image` key).
const webSaved =
    '{"body":[{"id":"67df1a8ad7bfee17574191be-1743008008112-7t6l3rp94","name":"Mandala Black New","artType":"Mandala","isActive":true,"x":240,"y":80,"width":600,"height":240,"rotation":0,"color":"#FF00FF"}],"isLocked":false,"isFavorite":false}';

const element = DesignElement(
    id: '67df1a8ad7bfee17574191be', name: 'Mandala', artType: 'Mandala', image: 'https://x/y');

DesignBootstrap bootstrap(DesignDocument doc) => DesignBootstrap(
      projectId: 'p1',
      name: 'Test',
      description: 'd',
      fabricProductId: null,
      fabricImage: null,
      elements: const [element],
      document: doc,
    );

void main() {
  test('parses a web-saved design and restores image from the element', () {
    final doc = DesignDocument.parse(webSaved, {element.id: element});
    expect(doc.shapes, hasLength(1));
    final s = doc.shapes.single;
    expect(s.image, 'https://x/y'); // restored by element id, like the web does
    expect(s.width, 600);
    expect(colorToHex(s.color), '#FF00FF');
    expect(doc.canvas, kDefaultCanvas);
  });

  test('round trip keeps the web keys and adds canvas', () {
    final doc = DesignDocument.parse(webSaved, {element.id: element});
    final json = jsonDecode(doc.encode()) as Map<String, dynamic>;
    expect(json.keys, containsAll(['body', 'isLocked', 'isFavorite', 'canvas']));
    final shape = (json['body'] as List).single as Map<String, dynamic>;
    expect(shape.keys,
        containsAll(['id', 'name', 'artType', 'isActive', 'image', 'x', 'y', 'width', 'height', 'rotation', 'color']));
    expect(shape.containsKey('cropSettings'), false);
    final again = DesignDocument.parse(doc.encode(), {element.id: element});
    expect(again.shapes.single.x, 240);
  });

  test('invalid designData yields an empty design instead of throwing', () {
    expect(DesignDocument.parse('not json', {}).shapes, isEmpty);
    expect(DesignDocument.parse(null, {}).shapes, isEmpty);
  });

  test('rotated hit testing', () {
    const s = PlacedShape(
        id: 'a-1', name: '', artType: '', image: null, x: 100, y: 100, width: 200, height: 20,
        rotation: 90, color: Color(0xFF000000));
    // 90deg rotation turns the wide bar into a tall bar around (200,110).
    expect(s.hits(const Offset(200, 10)), true);
    expect(s.hits(const Offset(100, 110)), false);
  });

  test('controller: add, gesture, undo/redo, delete', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final c = container.read(designerProvider.notifier);
    c.init(bootstrap(const DesignDocument()));

    c.addElement(element);
    var s = container.read(designerProvider);
    expect(s.shapes, hasLength(1));
    final start = s.shapes.single;

    // drag by (50, 30) then pinch to 2x
    c.pointerDown(start.center);
    c.scaleStart(start.center);
    c.scaleUpdate(start.center + const Offset(50, 30), 2, 0);
    c.scaleEnd();
    s = container.read(designerProvider);
    expect(s.shapes.single.width, start.width * 2);
    expect(s.shapes.single.center.dx, closeTo(start.center.dx + 50, 0.001));
    expect(s.dirty, true);

    c.undo();
    expect(container.read(designerProvider).shapes.single.width, start.width);
    c.redo();
    expect(container.read(designerProvider).shapes.single.width, start.width * 2);

    c.deleteSelected();
    expect(container.read(designerProvider).shapes, isEmpty);
    c.undo();
    expect(container.read(designerProvider).shapes, hasLength(1));
  });

  test('locked design ignores edits', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final c = container.read(designerProvider.notifier);
    c.init(bootstrap(const DesignDocument(isLocked: true)));
    c.addElement(element);
    expect(container.read(designerProvider).shapes, isEmpty);
  });

  testWidgets('dragging on the canvas moves the shape (gesture mapping through FittedBox)',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const shape = PlacedShape(
        id: 'e1-1', name: 'n', artType: 'a', image: null, x: 300, y: 200, width: 300, height: 200,
        rotation: 0, color: Color(0xFFFF0000));
    final container = ProviderContainer(overrides: [
      designBootstrapProvider('p1')
          .overrideWith((ref) async => bootstrap(const DesignDocument(shapes: [shape]))),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: DesignerScreen(projectId: 'p1')),
    ));
    await tester.pumpAndSettle();

    // Canvas is 900x600 logical shown ~784px wide => scale ~0.87.
    // Find the canvas: the shape centre is at logical (450,300).
    final box = tester.getRect(find.byType(FittedBox).first);
    final scale = box.width / 900;
    final centre = box.topLeft + Offset(450 * scale, 300 * scale);

    await tester.dragFrom(centre, const Offset(87, 0)); // ~100 logical px
    await tester.pumpAndSettle();

    final moved = container.read(designerProvider).shapes.single;
    expect(moved.x, closeTo(300 + 87 / scale, 3));
    expect(moved.y, closeTo(200, 1));
  });
}
