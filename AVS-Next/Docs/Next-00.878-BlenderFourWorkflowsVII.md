# AVS Next 00.878: Four Blender-style workflows VII and workbench controls

- Geometry: Subdivide Mesh, an editable Level socket from 0 to 6, transforms and material/UV reuse. AVS triangular faces refine as triangles rather than reconstructing original Blender quads.
- Sculpt: initialize face sets by loose parts or by material; expand/shrink one topological ring. Face sets are still session-local.
- Materials: Combine Color RGB/HSV/HSL selection, existing links/defaults preserved when switching.
- Physics: independent per-active-body collision shape, size, friction, restitution and initial velocity overrides within one Bake to Keyframes. The passive surface and clock remain shared; these are not live physics or body-body collision. Settings are a one-bake draft; generated curves are saved.
- 3D UI: left cursor tool, T/tool-shelf visibility, Shift+right-click cursor positioning, Shift+S and touch-accessible snap menu for object mode, mesh editor right-click smooth/flat shading and separate Physics properties page. Existing AVS timeline and renderer continue to be used; this is not full Blender parity.
- Local upstream sources examined: Blender 5.4 Alpha View3D toolbar, keymaps and Rigid Body Properties, geometry and shader nodes, Sculpt Face Sets.
