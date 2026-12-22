# AVS Next .870: Bake the final NLA Action to GLB/glTF

Four independently tested Blender-style additions for the shared 3D GUI. The shared timeline remains the only editor for animation in the workspace.
Physics: a bounded vertical single-active-body drop against a fixed origin plane, with gravity and restitution. Bake to ordinary AVS scene vertical keys (viewport Z, internal Y); no additional timeline, no mesh-to-mesh collisions, no interactive physics cache or general Blender solver.
Geometry Nodes: UV Sphere with Segments, Rings and Radius, outward triangulated surface with poles aligned to viewport Z and mesh corner UVs. No standalone anonymous UV output, fields or simulation zones.
Sculpt: Symmetrize in six directions with plane weld threshold; generated mesh, UVs and materials use the existing Undo and Apply workflow. No Dyntopo, voxel remeshing or multiresolution.
Shading: Clamp (Min/Max or Range), including linked scalar inputs and procedural rendering or baking. AVS still uses its normalized scalar domain. Not a full Blender shader/renderer port.
References: supplied Blender 5.4 Alpha snapshot node_geo_mesh_primitive_uv_sphere.cc, space_view3d_toolbar.py, node_shader_clamp.cc, properties_physics_rigidbody.py and rigidbody.py.
No .blend scene support, full Blender engine implementation, or equivalent non-Windows device validation is claimed.
