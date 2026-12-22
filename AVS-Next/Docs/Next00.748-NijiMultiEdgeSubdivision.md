# Next00.748 — Niji Multi-Edge Subdivision

## Release contract

- Cumulative base: Next00.730 / versionCode 730.
- Carries every cumulative change through Next00.747.
- Target: Next00.748 / versionCode 748.
- Runtime verification remains false until Flutter/Rust/WGSL and device builds are executed.

## 1. Multi-edge subdivision

- The Niji mesh editor derives unique existing edges whose two endpoints are selected.
- A dedicated batch-split control becomes available when at least two unique edges are selected.
- The operation creates exactly one midpoint per selected topological edge, including edges shared by two adjacent triangles.
- Every original triangle is rebuilt once according to its 0/1/2/3 selected-edge mask.
- The 1-edge, 2-edge and 3-edge patterns preserve the original triangle winding and avoid repeated document serialization.
- The complete edit is committed through the existing document save/undo route; newly created midpoint vertices become the selection only after a successful save.

## 2. Attribute and topology safety

- UVs, normals, colors, tangents, weights and bone indices use the same conservative interpolation contract as 00.747.
- Bone indices must agree at both endpoints of every split edge.
- Shared edges are keyed by sorted endpoint indices and are never duplicated per face.
- Non-manifold selected edges, degenerate source triangles, invalid indices, unknown vertex-indexed arrays, vendor extensions, deform bindings, Weld/Depth rigged Parts, and capacity overflow are rejected.
- `splitEdges` also exposes an explicit edge-set API for future Edge Loop/Ring selection without guessing from vertex IDs.

## 3. UI integration

- Adds a multi-edge split action to the existing Niji mesh editing toolbar.
- The selection status shows both selected vertex and derived edge counts.
- Single-edge split remains available and unchanged.

## 4. Tests

- Flutter document tests cover all-three-edge subdivision, explicit two-edge masks, adjacent/disconnected batches, shared midpoint identity, winding/area, attribute interpolation and invalid data rejection.
- `Tests/niji748_reference.py` independently checks every non-empty edge mask on a triangle, shared-edge identity, disconnected batches, winding, area and UV count.
- `Tests/package_checks.py` runs the 00.748 reference suite after the 00.747 suite.

## 5. Verification limits

- Python reference tests and existing Niji reference suites are run where available.
- Flutter/Dart tests, Rust compilation, WGSL validation, and real-device GUI/GPU execution require SDK/device environments and are not implied by source-level checks.
