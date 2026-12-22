# Next 00.740 — PathDeformer GPU Physics Batch

## Implemented

- Adds a bounded GPU batch solver for independent PathDeformer physics drivers (1..32 drivers, 2..8 points per path).
- Supports the existing `Pendulum` and `SpringPendulum` modes and preserves the CPU solver's sequential control-point update order inside each path invocation.
- Uses a fixed 128-float input record and 64-float output/state record. The record carries authored rest points, segment lengths, initial/current angles, angular velocities, positions, velocities, current deform offsets, transform matrix, root checkpoint, and existing physics settings.
- Batches direct, independent PathDeformer drivers in the renderer timeline. The GPU result includes integrator state so the playback session can checkpoint/restore it.
- Keeps editor/model-test sessions CPU by default. Nested/mixed scopes, missing path inputs, unsupported settings, invalid output, missing native symbols, GPU validation failures, and unavailable adapters use the existing CPU Path solver.
- The native solver performs one readback for the batch because the current Dart session owns checkpoint state and needs the current deformed path offsets. This is a GPU compute batch, not a no-readback physics state pipeline.

## Numerical/compatibility boundaries

- The CPU reference uses Dart double precision; the GPU solver uses f32. Exact numerical parity and stability over long sessions are not claimed until device tests are run.
- Direct independent paths are the only GPU-admitted topology. Nested or mixed Path scopes remain on CPU to preserve dependency order.
- The GPU path is opt-in through the existing renderer-timeline `allowGpuPhysics639` flag. Editor and NijiLive model-test behavior remains CPU-only by default.
- GPU state is applied only after the entire native batch returns finite, bounded output. A failed batch leaves motion objects untouched and the session runs the CPU path.

## Verification boundary

- Adds Rust validation tests for layout, point count, frame-time bounds, segment lengths, and the 32-driver cap.
- Adds Flutter bridge admission tests for record length, modes, point counts, dt, non-finite values, and batch size.
- Adds `Tests/niji740_reference.py` for FFI, renderer, shader, timeline opt-in, checkpoint state, CPU fallback, and release-contract source checks.
- Rust/Flutter compilation, WGSL validation, actual GPU execution, CPU/GPU numerical parity, long-run stability, and real-device performance remain unverified without the user's build/runtime SDKs and devices.
