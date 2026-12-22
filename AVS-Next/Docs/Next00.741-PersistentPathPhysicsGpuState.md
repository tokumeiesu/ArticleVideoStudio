# AVS Next 00.741 — Persistent Path Physics GPU State

## Summary

00.741 adds a renderer-owned 32-slot GPU state cache for eligible direct PathDeformer physics drivers. A 32-bit per-motion token is encoded as two exact 16-bit float fields in the existing 128-float input row. Rust maps tokens to stable GPU slots and evicts only slots not present in the current batch.

The WGSL solver reads the prior integrator state directly from the same-device storage buffer when a token is already resident. New or invalidated tokens initialize from the canonical CPU shadow state. The compute pass writes updated state back to the resident slot and writes only 16 deformation-offset floats per dispatched driver to a compact output buffer.

## State and rollback policy

The double-precision `PuppetPathMotion690` state remains canonical for checkpoints, editor preview and rollback. It advances in parallel with the GPU float state for the eligible playback subset. GPU offsets are accepted only when they remain within the configured per-component tolerance of the CPU reference. A mismatch, native dispatch failure, CPU-only scope, reset or checkpoint restore rotates the token so the next GPU dispatch reinitializes from canonical CPU state.

This is a guarded GPU-resident state cache, not yet a CPU-free physics solver. CPU reference integration remains active and Path Physics dependencies outside the direct independent subset remain CPU-only.

## Transfer reduction

The prior 00.740 ABI returned 64 floats per path (256 bytes). The 00.741 ABI returns 16 offset floats (64 bytes), a 4x reduction in GPU-to-CPU readback payload. The full integrator state remains on the GPU between frames. Inputs are still uploaded per active path, and one compact readback remains per batch.

## Compatibility

- The 00.740 FFI symbol remains unchanged for compatibility.
- 00.741 uses `avs_next_path_physics_batch741` and a separate renderer-owned solver.
- CPU-only editor and NijiLive model-test behavior remains the default.
- Unsupported, nested, ambiguous or failed GPU paths use CPU evaluation.
- Existing checkpoint/restore and whole-frame rollback remain CPU-canonical.

## Verification limits

Reference and source-contract tests are included. Rust/Flutter compilation, WGSL validation, real GPU dispatch and runtime parity/performance still require the platform SDKs and physical devices.
