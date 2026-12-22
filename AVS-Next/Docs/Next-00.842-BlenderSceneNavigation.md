# AVS Next 00.842: Blender-style scene navigation and mesh creation
Reference: user-provided Blender 5.4.0 Alpha source, archive revision 5192fc68e7a5496bbb1892722459146870dbc61c. Behavior was cross-checked with scripts/presets/keyconfig/keymap_data/blender_default.py, scripts/startup/bl_ui/space_view3d.py, source/blender/editors/mesh/editmesh_add.cc, and scripts/startup/bl_operators/add_mesh_torus.py. Blender reference sources retain their upstream license. No Blender source, icons, or binaries are bundled here; the shared AVS Dart/Rust paths are used.

- Scene GPU view: Object/Edit Mode and Vertex/Edge/Face controls are separate. Tab recalls the last selection mode; 1/2/3 switch it inside Edit Mode.
- Numpad 1/3/7 and Ctrl opposites, 2/4/6/8 orbit and Ctrl pan, 9 opposite orbit, plus/minus and mouse wheel zoom; Home frames the scene. Middle pointer orbit, Shift middle pan, Ctrl middle zoom; touch retains its current navigation.
- View menu exposes the six axis views and Frame All. N shows the real selected-item transform panel. Shift+Alt+Z and the header overlay button hide/show scene guides without editing the project. Existing camera lock, modifier edits and outliner/timeline routing are retained.
- Add > Mesh supports Plane, Cone and Torus through the ordinary scene creation command. The 32-segment cone has a logical planar base; the plane retains its logical quad and torus uses the original 48 × 12 sampling on an indexed triangle representation.

Scope: this is not a complete Blender port. The scene view still uses AVS orthographic projection; perspective switching, complete multi-mode selection extension and remaining primitive/tool/modifier parity are not included. No Blender file format compatibility is claimed.

