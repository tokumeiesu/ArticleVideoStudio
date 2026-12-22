# AVS Next 00.876: Four Blender-style workflows V

- Geometry Nodes: Icosphere with Blender Radius and Subdivisions, triangular topology and a corner UV atlas, using the shared graph preview and explicit apply.
- Sculpt: Mask from Mesh Boundary, detects true holes and open borders, propagates along visible mesh edges, and combines into the current session mask with one Undo.
- Materials: Blender Gamma and Brightness/Contrast with connectable sockets and editable defaults. GPU live material and image bake use the same operators.
- Physics: opt-in fall off the edge of a selected static convex quad. The body rests or slides on the finite surface under gravity, friction and restitution, then continues in free flight at its edge velocity. A missed finite plane never creates an invisible floor. Finite-plane reject mode is still available, and existing fixed-plane bakes and saved curves remain intact. This is single-object nominal-contact point simulation, not rolling, mesh-to-mesh collision or a live rigid body world.
- References inspected locally: Blender View3D Sculpt Mask menu and sculpt automasking; shader gamma and brightness/contrast nodes; Blender rigid body passive collision and Bake To Keyframes.
