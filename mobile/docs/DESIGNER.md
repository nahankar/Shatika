# DIY designer (Flutter) - plan and status

Problem: let a signed-in customer place, colour, move, resize, rotate and crop art elements on a chosen fabric, and save/load designs that the existing web app and backend understand.

## What the web designer actually does (read from DesignPage.tsx and the server)

- Fabric background = first image of the chosen product (`showInDIY` products), drawn `cover`.
- Elements come from `GET /design-elements` (`{_id, name, artType, image, isActive}`). Each is a **mask image tinted with a colour** (CSS `mask-image` + `background-color`), from a 36-colour palette.
- Placed shape JSON: `{id, name, artType, isActive, image, x, y, width, height, rotation, color, cropSettings?{top,right,bottom,left in %}}`. `id` = `<elementId>-<timestamp>-<random>`.
- Project `designData` is a **JSON string**: `{"body":[...shapes], "isLocked":false, "isFavorite":false}`. Older saves lack `image`; the web restores it by looking up the element id (we do the same).
- Features: drag/resize/rotate, crop, duplicate, delete, undo/redo, grid with 20px snap, lock, fabric switch, save with a thumbnail.
- **There is no fixed canvas size.** Coordinates are CSS pixels of whatever size the browser canvas was (real data has a shape at x=240 with width 600, so canvases are wider than 840px). The server-side thumbnail renderer assumes 600x400.

## Options considered

| | Approach | Pros | Cons |
|---|---|---|---|
| A | One `CustomPainter`, hand-rolled hit testing and image caching | Fastest drawing for hundreds of shapes | Must load and cache network images manually; colour-mask logic and crop clipping re-implemented by hand; most code |
| **B (chosen)** | Widget `Stack` inside a `FittedBox` (fixed logical canvas, scaled to the screen), one pointer/scale gesture layer, `ColorFiltered(srcIn)` for tinting, `RepaintBoundary.toImage` for thumbnails | Pointer coordinates are already in design units (FittedBox transforms hit tests), network images/caching come free, tinting equals the web's mask, tiny code, unit-testable controller | Many shapes (hundreds) would be slower than a painter; fine for this use |
| C | A canvas/painter package (e.g. `flutter_painter`, `flutter_box_transform`) | Ready-made handles | Built for freehand/text painting, not tinted masks; extra dependency and styling fight; still need our own save format |

Recommendation (and what is built): **B**. Lowest cost to validate, and if performance ever matters the rendering can move to a painter without touching the controller or save format.

## Save/load compatibility

- Mobile reads and writes the same `designData` string. Keys `body`, `isLocked`, `isFavorite` and every shape key are identical to web; `cropSettings` is only written when non-zero.
- Mobile adds one **additive key**, `canvas: {width, height}` (default 900x600), which the web ignores. Mobile uses it so a design reopened on a phone keeps its own frame.
- Mobile uploads its own 600px-wide PNG as `designThumbnail` (rendered on the phone), so it does not depend on the server's Puppeteer endpoint.
- Mobile sends `selectedProductId` on save, which is the field the server reads. (The web editor sends `productId`, which `updateProject` ignores; so web saves never change the linked fabric. Not fixed, reported.)
- **Known limitation:** because web has no fixed canvas, a design made on a large desktop window opens on mobile in the 900x600 frame and may look shifted or cropped, and a mobile design opened on web is placed in pixels of the web canvas. To make this exact, web should also adopt the `canvas` key and scale by it (small change in DesignPage.tsx). Until then, treat cross-device fidelity as approximate.
- SVG elements: Flutter's `Image` cannot decode SVG. All current elements are raster (Cloudinary URLs without extension). If admins start uploading SVGs, add `flutter_svg`.

## Gestures

- Touch down selects the topmost shape under the finger (rotated hit test); touching empty canvas deselects.
- One finger drags the selected shape; two fingers pinch to resize and twist to rotate (about the shape centre). Size/rotation sliders in the Style tab allow precise changes.
- Grid toggle snaps position to 20 units when a gesture ends. Lock disables all edits.
- One gesture or one slider drag is one undo step (50-step history).

## Milestones

1. **v1 (built, this commit):** open/save existing designs, new design from a fabric, add/move/resize/rotate/crop/colour, duplicate, delete, bring to front, undo/redo, grid snap, lock, favourite flag, fabric switch, thumbnail upload, delete project, unsaved-changes guard.
2. Device pass: tune handle sizes and gesture feel on real phones, empty/error states, image-load placeholders.
3. Web parity: crop with on-canvas handles, per-shape z-order list, rename/duplicate project.
4. Add a saved design to cart / order it (needs a product decision: a "custom design" line item on the order).
5. Make web read/write the `canvas` key so the two clients match exactly.

## Testing done

`flutter test`: 11 tests pass (web designData parsing from a real backup string, round trip, invalid data, rotated hit testing, controller add/gesture/undo/redo/delete/lock, and a widget test that drags a shape on the rendered editor and checks the coordinates move correctly through the scaled canvas). Not tested: real network images, thumbnail export, and real devices.
