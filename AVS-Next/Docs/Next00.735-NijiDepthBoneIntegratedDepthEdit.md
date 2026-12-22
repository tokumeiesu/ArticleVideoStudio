# Next00.735 — Niji DepthBone Integrated Depth Edit

## Scope

Connect the existing GridDeformer / PathDeformer Depth Edit viewport to the linked `DepthRigRoot` / `DepthBone` rest skeleton. This implements the authoring workflow described by nijigenerate discussion #164: define per-control-point depth, create a 3D rig, then bind bones to Grid/Path deformers. It does **not** claim a new runtime skinning solver or replace the existing baked-key evaluation path.

## Changes

- Resolve the unique `DepthRigRoot` that owns a binding to the selected Grid/Path target. Ambiguous multi-rig ownership or malformed bindings produce no overlay rather than guessing.
- Transform each bone rest head/tail from rig-local XY through world space into the selected deformer-local XY plane. Z remains in model units.
- Include projected bone endpoints in the viewport auto-fit bounds, draw the skeleton above the depth cage, show selected-bone labels, and prioritize endpoint hit testing over depth-point selection.
- Add explicit `Bone XY` and `Bone Z` drag constraints. XY inverts the current orthographic yaw/pitch projection; Z projects the pointer delta onto the camera depth axis. The target-local XY vector is transformed back into rig-local space before editing.
- Commit 3-axis endpoint edits through the existing DepthBone auto-refresh path, which regenerates only supported, complete baked Grid/Path keys and retains the existing manual/sparse-key safeguards.
- Permit DepthBone and per-control-point depth authoring on INP1/INP2 documents carrying the known `com.inochi2d.inochi-session.bindings` tracking extension. All edits still go through `PuppetDocument.changed`, preserving the INP1 extension tail and INP2 vendor extension map. Unknown vendor extensions and procedural depth-owned fields remain protected because their structural ownership is not known.

## Validation

- Added `Flutter/test/niji735_test.dart`: rig-to-target endpoint transform, XY/Z projection inverse, INP1 extension-preserving bone/depth edits, and big-endian INP2 extension-preserving bone/depth edits.
- Added independent reference tests for orthographic projection inversion, target-to-rig vector conversion, and extension preservation/source wiring.
- Flutter test execution and actual interactive viewport verification require the Flutter SDK/device and were not available in this source packaging environment.
- No runtime GPU skinning, GPU physics solver, NPU inference, or performance claim is included in this release.
