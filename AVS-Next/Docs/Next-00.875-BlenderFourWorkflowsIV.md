# AVS Next 00.875: Four Blender-style workflows IV

- Geometry Nodes: Merge by Distance, All/Connected modes, default 0.001, deterministic bounded vertex welding, per-face UVs and materials, point clouds before instancing. No general Blender fields, vertex-group/custom-attribute transfer or unlimited topology.
- Sculpt: Mask from Cavity, curvature contrast, blur passes, invert, blend mode and strength. One Undo, data remains an in-session sculpt mask. Not a Multires or Texture Bake operation.
- Materials: Hue/Saturation/Value with Blender socket order and defaults, Factor and Color. The application uses the same color operation for baking and GPU material preview. This is not Blender's full renderer.
- Physics: Passive planar scene object, choose a static coplanar convex quad that spans the bake range; evaluate transformed real geometry, object bounds at the projected contact center, bounce/friction, and bake to the existing timeline. Reject out-of-bounds contacts rather than inventing an invisible floor; no edge/rolling response or dynamic passive objects. New physics bakes store Blender-facing world XYZ once before native rendering; existing saved curves are untouched.
- Sources used locally: Blender Geometry Nodes Merge by Distance; Sculpt Mask from Cavity; node_shader_hueSat / Cycles and EEVEE; rigid-body collision panel and Bake To Keyframes operator.
