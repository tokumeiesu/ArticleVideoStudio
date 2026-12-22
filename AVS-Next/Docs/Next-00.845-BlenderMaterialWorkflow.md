# AVS Next 00.845 — Blender material workflow

Reference: Blender 5.4.0 Alpha source tree supplied by the user, commit
5192fc68e7a5496bbb1892722459146870dbc61c:
scripts/startup/bl_ui/properties_material.py (MATERIAL_UL_matslots and
EEVEE_MATERIAL_PT_context_material) and source/blender/editors/object/object_material.cc.
The panel is an original AVS implementation of this workflow, not a bundled
Blender runtime.

1. Use the Material Properties tab in 3D Modeling.
2. Press + beside the scrollable list to stage a slot, then New to create
   the material. Minus cancels an empty staged slot or removes a selected
   existing slot. The temporary empty slot is not an AVSM object.
3. Set the name by double-clicking the material row or using the rename
   button. Duplicate creates an independent copy within the mesh.
4. In Edit Mode, select the geometry and use Assign, Select, or Deselect.
   Select adds affected faces; Deselect subtracts them, both preserve
   selections outside that material. From Vertex/Edge Mode, existing
   complete-face selections carry into Face Mode. Object Mode never
   changes face selection from this panel.
5. Material Preview in the panel is the same mode as the top viewport
   shading button. Save with Apply Changes; undo/redo uses existing mesh
   history. The shared AVS timeline, clips, and markers remain unchanged.
6. Material names and visual assignments survive AVSM save and re-open;
   legacy nameless slots continue to load without migration.

The workflow does not introduce globally linked material datablocks,
Blender's EEVEE, or persistent empty slots. The default slot is pinned by
AVS. PBR/texture support is AVS' existing equivalent.

