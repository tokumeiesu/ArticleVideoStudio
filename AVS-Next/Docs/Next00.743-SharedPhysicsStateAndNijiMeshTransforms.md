# AVS Next 00.743 — Shared Physics State & Niji Mesh Transforms

## Scope

00.743 is an additive cumulative update based on the immutable 00.730 manifest. It retains all 00.731–00.742 changes.

## Shared persistent physics state manager

- Adds `gpu_physics_state743.rs` as the common lifecycle manager for persistent GPU physics tokens.
- Uses separate Connected and Path domains. Each domain has its own 32-slot bank, preventing a Path batch from evicting Connected state while sharing one implementation of token validation, LRU assignment, invalidation and reset semantics.
- Both `PhysicsSolver742` and `PathPhysicsSolver741` now request slots from the shared manager.
- A failed GPU dispatch invalidates the affected domain's tokens so the next call reinitializes those GPU state slots rather than trusting stale integrator state.
- Existing 00.639, 00.740, 00.741 and 00.742 public ABIs remain unchanged.

## Niji mesh editing

- Adds Rotate and Scale tools to the existing mesh editor.
- Transforms only the currently selected vertices around their selection centroid.
- Rotation and uniform scale preview use the same frozen mesh frame and inverse affine mapping as direct vertex editing.
- The commit sends per-vertex deltas through the common mesh document edit path. It edits base mesh vertices when no deformation key is armed, or the selected key offsets when a key is armed.
- The edit preserves vertex topology, UVs, indices, texture references and unrelated document/vendor data.
- Scale is uniform in this viewport tool; per-axis numeric transform controls and custom pivot placement remain future work.
- Invalid, non-finite, out-of-range or no-op transforms are rejected before a document write.

## Tests

- Adds `Tests/niji743_reference.py` for shared-domain isolation, stable token reuse, LRU safety, transform math and GUI-to-document wiring.
- Adds `Flutter/test/mesh_transform743_test.dart` for centroid, rotation, scale and invalid-input behavior.
- Updates the 00.741/00.742 source-reference assertions for the shared state manager.
- Adds the new reference test to `Tests/package_checks.py`.
- SDK-free Python reference and five-platform adapter staging tests can run in this environment. `Tests/package_checks.py` reached its 300-second execution limit after many earlier checks had passed; it did not finish, so it is not reported as a full-suite pass. Flutter/Dart/Rust compilation, WGSL validation and physical GPU runtime tests require the corresponding SDKs and hardware and are not claimed as passed.

## Remaining limitations

- The two GPU solvers retain separate GPU buffers and separate 32-slot state banks; the lifecycle policy is shared, not the underlying integration buffers or compute pipelines.
- Connected and Path physics still use CPU shadow calculations for canonical checkpoints and parity/fallback.
- Path Physics still performs one compact readback per batch; this update does not make the physics pipeline fully readback-free.
- The new mesh Rotate/Scale tools are viewport transforms, not a complete NijiLive editor replacement.
