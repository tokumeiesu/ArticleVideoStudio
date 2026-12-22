# Next 00.621 — Niji Depth Tools

Fixed cumulative base 00.607. 00.608–00.620 are retained.

- Depth viewport uses the upstream local-bounds display scale (0.42 / 2.9), with negative projection Z for stored positive depth; drag inversion uses the same scale.
- Select two distinct points and open Depth Ring / Bake. Amount, width and falloff update the preview; apply once to commit. Endpoints are ordered by control-point index; default angles 180 and 0. This ports the single-ring normal-surface sample, not multi-ring Hermite interpolation.
- Select one point and open Flatten Depth Plane / Bake. Target, radii, rotation and strength are configurable. A target of zero uses the outer ring mean, or inside mean if no outer samples exist. The edge strength is tapered.
- Preview/cancel do not write the model. Apply uses the existing revision-guarded depth save and undo pathway. Existing procedural/unknown extension data are still protected by PuppetDepth619.editable. Only the standard `depths` array is written. No procedural depth-ops history is created; this is explicitly a baked operation, not full nijigenerate tool parity. The model renderer, DepthBone and multiple-ring surfaces remain unimplemented.
- Reference: attached nijigenerate source, viewport/depth/tools/operation.d, ring.d, plane.d and common/targetview.d. Adapted formulas from BSD-2-Clause source (Copyright 2024 nijigenerate Project); see included license.
- Python numerical and source checks are independent of Dart execution. Flutter tests included but not run without SDK.
