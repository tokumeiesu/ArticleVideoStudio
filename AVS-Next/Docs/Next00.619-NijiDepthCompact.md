# Next00.619 — Niji Depth Compact

Cumulative from exact Next00.607. Retains 00.608–00.618.

## Depth metadata

The supplied nijigenerate `ext/nodes/exdepthmapped.d`, `exgriddeformer.d`, `expathdeformer.d` and `exdepthops.d` define editor-only `depths` (one finite scalar per control point). Inspector → Depth mapping now reads, initializes, edits, resets and clears these values on GridDeformer and PathDeformer nodes. Values are persisted in INP1 using the upstream field, with common save/undo; unchanged textures/extensions remain intact. Unknown extension data, other depth fields/procedural operations and malformed arrays are protected from editing. The ordinary 2D preview accepts validated `depths` metadata; it does not evaluate depth rotation, depth drawing, depth bones or procedural depth operations. This is not a full depth workspace. Control point numeric list displays the first 256 values; reset/initialize apply to the whole array. Existing Path curve changes with depth metadata stay restricted.

## Compact Grid

Tool Settings → AutoMesh / Compact Grid (4, 8, 16, 32) reuses 00.618 alpha cell analysis and filtering margin for unrigged rectangle PNG Parts. Greedily joins fully occupied cells in rectangles of at most 4×4 cells, adds matching vertices at adjacent rectangle boundaries, triangulates with a center fan if boundary subdivisions are necessary, and preserves position/UV and texture payload. Falls back to the old Alpha Grid when the compact result does not reduce triangle count. E.g. fully opaque 8×8 cells: 128 to 8 triangles (81 to 9 vertices); actual rigging density must be chosen appropriately. The ordinary Alpha Grid remains available. Not a port of upstream Contours, Optimum or Skeletonize. No change to unsupported KRA, multi-deformer, DepthBone or live rendering restrictions.

## Verification

`Tests/niji619_reference.py`: five independent geometry/source checks, including 80 seeded irregular masks, hole coverage, signed area and T-junction checks. Existing 00.606–00.618 Python references run. Five Flutter tests added; no Flutter/Dart SDK available in authoring environment, so compilation and native/GUI execution remain unverified. Numeric reference geometry is not a benchmark or native execution.
