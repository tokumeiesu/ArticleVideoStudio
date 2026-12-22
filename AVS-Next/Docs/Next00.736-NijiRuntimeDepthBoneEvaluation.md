# Next00.736 — Niji Runtime DepthBone Evaluation

## Scope

Connect supported DepthRigRoot / DepthBone parameter drivers to the existing live PuppetPose606 GridDeformer / PathDeformer evaluation. This replaces interpolation of generated baked deform keys with continuous evaluation of the authored bone pose for eligible rigs. It is a runtime CPU skinning bridge feeding the existing GPU Grid/Path vertex deformation and GPU mesh raster stages; it is **not** a no-readback GPU DepthBone solver.

## Changes

- Resolve each rig's linked Grid/Path targets and parameter driver bindings using the existing DepthBone channel contract (`transform.r.x/y/z`, `transform.t.x/y/z`). Sparse driver grids use the existing Niji sparse interpolation and parameter sampler.
- Verify the complete generated deform-key grid against the canonical double-precision `PuppetSkin628.offsets` result at every authored parameter grid point. Only an exact compatible grid is eligible for live evaluation.
- At playback values between authored grid points, evaluate the bone FK/quaternion pose and top-K spatial influences at the actual parameter value, then produce target-local Grid/Path offsets.
- Skip only the corresponding generated deform keys for successfully live-evaluated targets. The normal pose pipeline then evaluates Grid/Path and feeds the existing GPU affine/vertex deformation renderer.
- Manual, sparse, modified, shared, unknown-extension, non-planar, unsupported Source Rotation, or unsupported nested target cases remain on the established baked-key/diagnostic path. Each rig is staged all-or-none; no partial target publication.
- Exact grid coverage is cached per immutable `PuppetDocument` identity and parameter. Editing creates a new document snapshot and naturally invalidates the cache.

## Compatibility / limits

- INP1/INP2 data layout, authored bone drivers, generated deform keys, undo/save, and GPU mesh ABI are unchanged.
- The live bone influence solver currently uses the canonical CPU/double-precision `PuppetSkin628` solver. The existing GPU DepthSkinner672 remains an authoring-key candidate with CPU parity and readback; it is not dispatched from the playback path.
- Grid/Path downstream deformation continues through the existing GPU vertex pipeline when admitted; unsupported candidates retain existing CPU fallback.
- Native upstream special yaw/source-plane pivot, non-planar rig/target transforms, source rotation correction, rotation limits, arbitrary nested targets, and GPU physics remain unsupported.

## Validation

- `Flutter/test/niji736_test.dart`: continuous intermediate-angle playback equals direct spatial skinning; manually modified baked keys disable live replacement; linked targets remain all-or-none.
- `Tests/niji736_reference.py`: randomized intermediate-pose interpolation divergence, canonical-key admission, and source wiring.
- Flutter/Dart execution, Rust compilation, WGSL validation, and real-device GPU rendering require SDKs/devices not present in this packaging environment.
