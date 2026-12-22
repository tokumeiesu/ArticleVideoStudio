# AVS Next 00.738 — Niji PathDeformer DepthBone GPU Skinning

## Scope

00.738 extends the 00.730 fixed cumulative baseline and retains 00.731–00.737. It adds PMDF mode 15 for eligible direct PathDeformer targets and removes the redundant per-control-point CPU influence solve when a PMDF packet is emitted and admitted.

## Path runtime flow

1. The existing canonical DepthBone FK builds bounded 20-float source transforms.
2. For a direct supported PathDeformer, the path control polygon and depths are emitted as PMDF skin points.
3. The GPU compute output is transformed from rig-local displacement into normalized path-control coordinates and written to a same-device storage buffer.
4. The PathDeformer vertex shader adds those offsets to its normalized control polygon before Bezier/Catmull-Rom evaluation and tangent transport. Path-mode opacity and mask cutoff stay in `grid_01.w`; the normal-coordinate vertex attribute is not overwritten by the mask threshold.
5. The child Part uses the same-device vertex-stage storage binding; there is no CPU readback.

## Compatibility

- `PuppetPose606.evaluate` remains CPU-only by default for editor previews, depth tools, and non-render consumers. The native 2D frame renderer opts into GPU packet-only evaluation explicitly through `PuppetTimeline642`. Physics driver dependency layers remain CPU-evaluated for correct anchors; only the final render pose is re-evaluated with GPU packets.

- Path GPU admission is limited to direct, non-nested PathDeformer scopes with ordinary leaf Parts and 2–8 controls.
- Nested, pair/triple, physics, welded, manually edited, sparse, unsupported, or conflicting targets remain on the canonical CPU route.
- If a generated packet cannot be admitted or the geometry builder cannot consume it, the entire pose is recomputed with GPU skinning disabled. An unskinned frame is not intentionally submitted.
- Packet-only mode skips the redundant CPU per-control-point influence loop after a valid packet is produced. CPU FK and canonical source construction remain on CPU; the first-time baked-grid compatibility verification remains CPU-based and cached by immutable document identity.

## Verification

- Added PMDF mode 15 path packet decode tests, Path curve geometry tests, and independent path-control transform/reference checks.
- Added static contracts for packet-only CPU-solver avoidance, path shader consumption, and full CPU fallback on rejected packets.

## Not verified

No Flutter/Dart, Rust/Cargo, or WGSL compiler is available in this environment. Flutter tests, Rust unit tests, shader validation, real GPU dispatch/render, model compatibility, and measured performance remain unverified.
