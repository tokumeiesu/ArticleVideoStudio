# AVS Next 00.880: Blender-style edit tools, axis locks and four workflows

- Mesh Edit: Select tool group offers Box, Circle (C) and Lasso. Mouse and touch gestures use the same projected-mesh element filters and support additive selection; Circle wheel adjusts the brush. Through-selection like the existing Box tool; Blender solid-view occlusion is not replicated yet.
- Properties: separate per-axis lock buttons for location, rotation and scale; persist on the placement and Undo. Manual typed/native placement operations (gizmo group, cursor snap, clear) honor these locks. See the Object tab. Existing animation, inherited motion and physics are deliberately not frozen.
- Geometry Nodes: positive Scale Instances (Center and Local Space) and Translate Instances; keeps instances until Realize and composes the full basis. Constant inputs; general fields and negative/zero scales are out of scope.
- Sculpt: Grab on the view plane, original footprint, mask, visibility, pressure and symmetry; one Undo/Cancel per stroke.
- Materials: Separate Color RGB/HSV/HSL with component sockets, original links kept and relabeled on switching; existing RGB projects preserved.
- Physics: FPS and frame step for Bake to Keyframes on the shared timeline; start/end and physical contact events retained. Finite-floor validation stays dense; not a live multi-body solver.
- Upstream compared locally: Blender 5.4 Alpha Object transforms, Select tools, Grab brush, geometry instance node implementations, separate color and rigid-body Bake operator.
