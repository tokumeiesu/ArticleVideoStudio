# Next 00.622 — Niji Depth Bake

Fixed cumulative base 00.607; retains all updates through 00.621.

- Select an initialized depth-mapped GridDeformer or static PathDeformer, arm a parameter, select a key and open **Depth → Deform Key**. Yaw/pitch sliders, cage-center or origin pivot and the textured pose preview are in the same 2D modeling dock. Apply writes a single standard `deform` binding key; cancel writes nothing. Replacing a set key requires explicit permission. Other keys, depth data, base geometry and texture/extension bytes stay unchanged. Uses existing revision-guarded save and undo route.
- Rotation is a local orthographic projection with the AVS depth viewport's sign and local-size scale, not the full upstream DepthBone skinning transform. Upstream `commands/depth/bone.d` was inspected: depth rig runtime, source settings, root-space scale and skin matrix are distinct from this local bake. No new file format or fake DepthBone. Only supported direct-child Part scopes are eligible; unknown depth/welding/extension data protected. Path transport remains the earlier approximation. Unset neighboring keys and unrelated unsupported bindings can still limit preview interpolation.
- Source tests and numerical matrix-reference checks are independent of Dart execution. Flutter tests included, not run without SDK. No live-renderer scope expansion.
