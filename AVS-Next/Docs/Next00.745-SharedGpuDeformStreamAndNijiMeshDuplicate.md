# Next00.745 — Shared GPU Deformation Stream & Niji Mesh Duplicate

## 基準・配布

- 正規累積基準: Next00.730 / versionCode 730
- 00.744までの変更をすべて含む累積更新。中間ZIPの個別適用は不要。
- 今回のターゲット: Next00.745 / versionCode 745

## 1. Shared same-device GPU deformation stream

- Direct Grid DepthBone (PMDF mode 14) and direct Path DepthBone (mode 15) outputs now reserve disjoint `vec2<f32>` ranges in one reusable per-raster GPU Storage Buffer.
- `GpuDeformStream745` owns per-frame range allocation, geometric capacity growth, device storage-limit checks and frame cursor reset.
- `DepthSkinner672::dispatch_gpu_into_buffer_at` writes into the reserved point offset. The existing zero-base API remains as a compatibility wrapper for authoring/readback paths.
- The output base is carried in the previously unused `Affine659.grid_v.y` field. The puppet vertex shader selects `skin_offsets737[base + i]`; `grid_v.x` and all existing Grid/Path projection fields remain unchanged.
- Queue submissions are serialized on the renderer's existing device/queue. Every range is rewritten before the final draw submission; no CPU readback is introduced.
- Output base is constrained to exactly representable f32 integer range and the combined storage binding limit. Any reservation, dispatch, or validation failure aborts the native puppet raster so the existing higher-level CPU/Canvas fallback remains available.
- This unifies the DepthBone geometry output allocation for Grid and Path. It does not yet move Connected/Path Physics state or solver output into this stream; those physics solvers retain their existing compact readback contracts.

## 2. Niji mesh duplicate operation

- Added a Duplicate button to the existing Points / Lasso mesh editor toolbar.
- Selected vertices are copied with a small local-space offset; the copied vertices become the active selection.
- A triangle is duplicated only when all three of its source vertices are selected. Partial selections produce loose duplicated vertices, avoiding accidental partial-face creation.
- UVs and recognized per-vertex normals/colors/tangents/weights/bone attributes are copied with each selected vertex.
- Existing face winding/order, texture references, origin and unrelated mesh metadata are retained.
- Unknown vertex-indexed metadata, vendor extensions, deformation-key bindings, unsupported Part types, invalid indices, and capacity overflow are rejected instead of silently corrupted.
- The operation uses the existing document save path and therefore retains the existing project revision and undo history behavior. The editor waits for the save result before selecting the duplicated vertices; failed saves do not change selection.
- Topology duplication remains disabled for armed deformation-key editing, consistent with the existing topology mode restrictions.

## 3. Tests

- `Tests/niji745_reference.py`: shared range allocation, output base routing, source integration and independent mesh duplicate reference cases.
- `Core/avs_core/src/gpu_deform_stream745.rs`: contiguous ranges, frame reset, empty-range rejection and overflow tests.
- `Core/avs_core/src/gpu_skin672.rs`: output base, byte-range and storage-limit checks.
- `Flutter/test/mesh_topology745_test.dart`: full-face duplicate, partial selection, UV copy, recognized vertex attributes, unknown metadata rejection and invalid index handling.
- Python source-reference tests were run for 00.743–00.745. Flutter/Dart and Rust SDK tests were not run because the SDKs are unavailable in this environment.

## 4. Verification limits

- No Rust/Flutter compilation or WGSL validation was available.
- No real GPU adapter execution, rendered-image comparison, device loss testing or FPS benchmark was performed.
- No actual INP1/INP2 model fixture was edited in the GUI. Source-level guards and reference tests do not establish full upstream NijiLive compatibility.
- `package_checks.py` and the full five-adapter staging suite were not completed in this delta-only workspace because the unchanged base `Tools/build.py` is not included in a cumulative delta payload.
