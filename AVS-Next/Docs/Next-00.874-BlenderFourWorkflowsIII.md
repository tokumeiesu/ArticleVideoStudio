# AVS Next 00.874: Four Blender-style workflows III

All four features use the existing 3D workspace. Animation is still on the shared AVS timeline.

- Geometry Nodes: Cone primitive with Blender-style vertices, side/fill segments, top/bottom radii, depth and N-gon/Triangle Fan/None. Z=0 at the base in Blender-facing view, UV coordinates on the generated mesh. No anonymous output-attribute sockets.
- Sculpt: Mask menu Smooth, Sharpen, Grow, Shrink, selected iteration count, logical edge adjacency, atomic Undo/Redo. Masks remain temporary; existing geometry and asset files are not changed by the mask operators.
- Shader: Math node operation selector, Blender-style Value sockets and optional Clamp. Ten scalar operations; the same evaluated values are used for viewport materials and ORM baking. Not Cycles or Eevee.
- Physics: Bake to Keyframes can now use a single fixed inclined plane (slope 0-75 degrees, azimuth from display positive X toward positive Y). Gravity/initial velocity, shape support offset, rebound and tangent friction work against the plane, with the previous exact flat code kept at slope zero. The selected clip's ordinary position curves preserve unrelated channels; no live Bullet world, passive collider mesh, spin, bounded ramp or object-object contacts. The sphere uses its radius and the box a user-supplied normal offset.

References from the supplied Blender source: node_geo_mesh_primitive_cone.cc; sculpt_filter_mask.cc and space_view3d.py; node_shader_math.cc; properties_physics_rigidbody.py and rigidbody.py.
