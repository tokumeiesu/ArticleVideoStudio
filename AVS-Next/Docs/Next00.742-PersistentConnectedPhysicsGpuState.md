# Next 00.742 — Persistent Connected Physics GPU State

## Scope

Add an additive persistent GPU execution path for eligible `SimplePhysics` drivers. The 00.639 ABI and solver remain intact for compatibility. The timeline renderer opts into 00.742; authoring and NijiLive model-test sessions remain CPU-only by default.

## Input and output contract

- One driver input row: 16 `f32` values.
- One driver flags row: 4 `u32` values.
- `flags[0]`: pendulum/spring-pendulum selector (`0` or `1`).
- `flags[1]`: local-only selector (`0` or `1`).
- `flags[2]` and `flags[3]`: low/high 16-bit words of a nonzero 32-bit motion-state token.
- Maximum 32 independent drivers per dependency layer.
- Output: four `f32` values per driver (`dx`, `dy`, `bobX`, `bobY`).

The original first eight input floats initialize a fresh GPU slot only. Existing tokens preserve their `state0` and `state1` storage between frames; parameters and flags are refreshed each dispatch.

## GPU state management

A 32-slot `SlotMap742` tracks tokens and last use. Tokens in the active batch cannot be evicted. A free slot is preferred; otherwise the least-recently-used inactive slot is replaced. Reset, restore, hidden/unavailable anchor, native failure, invalid output, and CPU/GPU parity mismatch rotate the Flutter token so the next GPU invocation initializes from the canonical CPU shadow.

The GPU state buffer stores anchor, bob, angular velocity and linear velocity. The compute shader runs the existing pendulum and spring-pendulum RK4 equations and writes a compact deformation result. The output readback is 16 bytes per driver, compared with the previous 48-byte state/result packet (one-third the readback size, a 66.7% reduction).

## Canonical state and fallback

`PuppetPhysicsMotion637` remains the double-precision canonical state for checkpoints, rollback and deterministic fallback. It advances in parallel with the GPU result. The GPU result is admitted only when all four output values match the CPU shadow within the bounded tolerance. A mismatch invalidates that token and uses CPU output for the frame. This version therefore persists GPU state and reduces readback, but does not remove CPU integration or provide a no-readback solver.

Topological dependency layers remain CPU-scheduled. Each layer dispatches its eligible drivers together so the next layer can sample the canonical pose. Unsupported or failed GPU execution falls back to the existing CPU path.

## Verification

Added Rust tests for token validation, duplicate/zero token rejection, parameter bounds, slot reuse, inactive LRU eviction and compact output size. Added Flutter tests for ABI layout, token encoding, input bounds and CPU/GPU parity admission. Added `Tests/niji742_reference.py` and wired it into `Tests/package_checks.py`. The Apple C ABI header includes the additive symbol.

SDK-free reference and adapter tests can run without native compilers. Rust/Flutter compilation, WGSL validation, hardware GPU execution, long-duration stability and measured performance remain unverified until the corresponding SDK/device test environment is available.
