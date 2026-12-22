# Next00.191 – SceneEditInterchange

Reference: Foundation05.39 StudioModelingSceneGlb453.cs (wrapper transforms, object IDs and membership metadata), WorkspaceWindow.ModelingFix54.cs (last operation).

- Standard static single-scene binary GLB, up to 32 mesh placements, 128 scene nodes, 32 MiB standard file. Reuses MeshGltf decoder; preserves world-space size and position with per-placement normalization. Parent links for mesh ancestor or AVS metadata. Native AVS snapshots retain priority. One root camera and one white directional light; other light types, multiple cameras/lights, skin, animation, matrices and unsupported material extensions rejected. Standard imports bake the source node rotations/scales into vertices; arbitrary source local pivots and original normals are not restored. Not full old Avalonia export parity.
- Batch vertex/edge/triangle face IDs, zero-based ranges, independent per-placement selection. Move, rotate, scale, inset/extrude/subdivide. Uses the existing Core atomic replacement; unsupported geometry rejected before commit. Not direct multi-mesh viewport edit.
- F9 immutable pre-operation replay for extrude distance, inset width, bevel width, loop slide; existing undo entry retained. Loop count and bevel segments stay fixed.
- Multi-light GPU, ray tracing, collection UI parity, live geometric snap and full relative animation remain incomplete. Flutter/Rust compilation and device tests not run in this environment.
