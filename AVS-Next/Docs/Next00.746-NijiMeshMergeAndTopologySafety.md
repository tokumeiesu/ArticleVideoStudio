# Next00.746 — Niji Mesh Merge & Topology Safety

## 基準・配布

- 正規累積基準: Next00.730 / versionCode 730
- 00.745までの変更をすべて含む累積更新。
- 今回のターゲット: Next00.746 / versionCode 746

## 1. Selected vertex merge

- Added a Merge action to the existing Niji Points/Lasso topology toolbar.
- Two or more selected vertices merge to their arithmetic centroid; at least three mesh vertices must remain.
- The lowest selected source index is retained as the canonical vertex; other selected vertices are removed and all vertex-indexed arrays are compacted in the same order.
- Every triangle is remapped. Triangles that become degenerate after merging are removed; unrelated triangles preserve their original winding and order.
- The resulting merged vertex becomes the active selection only after the document save succeeds.

## 2. Seam and metadata safety

- UV coordinates for all selected vertices must match within 1e-6; otherwise a UV seam would be destroyed and the operation is rejected.
- Recognized per-vertex normals, colors, tangents, weights and bone attributes must have a valid stride and structurally matching values across the selected vertices, including nested arrays/maps.
- Unknown vertex-indexed arrays, vendor extensions, deformation-key bindings, welded/depth-rigged parts, invalid indices and unsupported part types are rejected rather than guessed.
- Existing origin, texture references, unrelated metadata, face winding and non-selected vertices are retained.
- The existing document encode/parse and save/undo path is used.

## 3. Tests

- `Tests/niji746_reference.py`: independent centroid merge, degenerate-face removal, compacted UV/attribute arrays, UV seam rejection, and differing-weight rejection.
- `Flutter/test/mesh_topology746_test.dart`: full document-level merge, face cleanup, per-vertex array compaction, UV seam rejection, skinning attribute mismatch, unknown metadata and invalid selection.

## 4. Verification limits

- Python reference test executed successfully.
- Flutter/Dart analyzer and widget tests were not executed because the SDK is unavailable.
- No actual INP1/INP2 model fixture was edited in the GUI; source-level checks do not establish complete upstream NijiLive compatibility.
- Rust/WGSL/GPU code is unchanged from 00.745 and has not been recompiled in this environment.
