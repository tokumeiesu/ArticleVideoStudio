# Next00.672 — Niji GPU Bone Skinning

Reference: nijigenerate `commands/depth/bone_gpu_async.d`, `panels/inspector/depthbone.d`. This is the first GPU authoring integration for the existing spatial FK/IK solver, not the upstream persistent key-refresh runtime.

- Explicit single-key application runs in a Dart worker isolate. Existing CPU preview remains unchanged. The shared Rust wgpu device runs a WGSL compute pass (distance to bone segment, linear/Gaussian weights, UUID-stable top 16 influences, normalized weighted displacement). CPU FK prepares the transforms; output is read back for ordinary deform-key persistence. No new GPU toggle or alternate model format.
- Compare GPU-derived target-local offsets against the existing double-precision reference (absolute tolerance 1e-5 plus 1e-6 relative). Use CPU result on unsupported input, failed native call, or disagreement. Both solvers currently run; this is not a measured speed improvement.
- 128 sources, 32768 vertices, 16 influences for GPU only. CPU retains existing limits. Source Rotation, special depth planes and constraints retain existing restrictions; batch, live automatic refresh, and runtime bone deformation remain CPU/unimplemented as before.
- iOS/macOS static symbols retained. Shared native ABI used on Windows, Linux and Android. Actual builds and devices unverified.
- Inspector uses upstream Depth Rig / Depth Bone / Rest Head Position / Rest Tail Position / Rest Roll Angle labels. Existing dialog is still AVS-specific; upstream Fit Z, Standard Parameters, force refresh and exact viewport workflow remain pending.
- Tests: `python -B Tests/niji672_reference.py` (NumPy CPU float32 emulation; not GPU proof); native ignored GPU test `cargo test -p avs_core gpu_translation -- --ignored` from Core on a supported device. Existing CPU and GPU curve/mesh behavior unchanged.
