# AVS Next 00.737 — Niji No-Readback DepthBone GPU Skinning

## Scope

00.737 extends the 00.730 fixed cumulative baseline and retains 00.731–00.736. It introduces the PMDF affine packet and a same-device DepthBone compute-to-vertex path for eligible direct GridDeformer targets.

## Runtime flow

1. Flutter evaluates the DepthRigRoot / DepthBone hierarchy and builds canonical bounded source transforms. The CPU double-precision result is retained as the compatibility oracle and conflict fallback; the final admitted grid displacement is nevertheless produced and consumed by the GPU without readback.
2. For a verified direct GridDeformer target, the pose emits a compact PMDF packet containing rig-local cage points, canonical 20-float bone sources, influence count, falloff mode, and a rig-to-clip displacement matrix.
3. Rust validates every geometry slot, source, point, matrix, count, and byte budget.
4. `DepthSkinner672::dispatch_gpu_into_buffer` dispatches compute without mapping or reading the output buffer back to CPU.
5. The same GPU output storage buffer is bound at vertex-stage binding 8. PMDF grid mode 14 interpolates the computed control-point displacements using the existing 2×2, 5–8, or 9–17 nonuniform grid axes.
6. The normal mesh vertex/raster pipeline consumes the result on the same device and queue.

## Compatibility and fallback

- Only eligible direct GridDeformer targets with bounded source and cage counts use PMDF.
- PathDeformer, unsupported transforms, multiple overlapping deformation contributions, manual/sparse key grids, welded models, and unknown structures retain the canonical CPU path.
- A tri-state native capability probe initializes/reuses the compositor device and distinguishes no native GPU (0), native mesh raster without PMDF storage (2), and PMDF-capable GPU (1). If the adapter lacks the required storage bindings, Flutter uses `PuppetPose606.cpuFallback737()` and submits the ordinary CPU-offset packet; if no native GPU exists, it returns to the common Canvas raster path. It does not intentionally display an unskinned pose.
- PMD4–PMDE packets remain unchanged. PMDF inherits the PMDE extension planes, then appends one 32-byte skin header per geometry and its point/source payload.
- Authoring readback (`dispatch`) remains available for parity checks. Playback uses `dispatch_gpu_into_buffer` and never maps the output.

## Verification

- Added Rust PMDF decode, empty-slot, count, non-finite matrix, and trailing-byte tests.
- Added Flutter tests for PMDF grid mode, clip-space transform, packet bounds, and CPU fallback.
- Added `Tests/niji737_reference.py`: 10,000 random affine-composition checks and PMDF framing / no-readback source-contract checks.
- Python reference tests 729–737 pass.

## Not verified in this environment

No Flutter/Dart, Rust/Cargo, or WGSL compiler is installed. Therefore the Flutter tests, Rust unit tests, real shader validation, GPU adapter dispatch, actual device render, and measured playback performance have not been executed. The code is source-integrated but runtime GPU verification remains required.
