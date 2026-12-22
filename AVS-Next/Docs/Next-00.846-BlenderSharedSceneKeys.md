# AVS Next 00.846 — Blender-style object key workflow on shared timeline

References: Blender 5.4.0 Alpha source 5192fc68e7a5496bbb1892722459146870dbc61c,
scripts/presets/keyconfig/keymap_data/blender_default.py (3D View I and
Alt+I) and scripts/startup/bl_ui/space_dopesheet.py (keyframe workflow).
AVS project time and native 3D pose keys remain authoritative.

Select one native AVSM placement in Object Mode. I inserts/updates the
object's placement pose at the shared playhead; Alt+I removes its current
key. The same operations are on the shared timeline's 3D key row alongside
prev/next and selectable time diamonds. The toolbar diamond hides the row
in all workspaces without hiding markers or changing the project.
Edit Mode retains I for Inset; the local mesh shape is not keyed by I.

In the object transform Properties, enable Direct key editing at playhead
to enter the evaluated position, rotation or scale numerically. Each
confirmation writes one full native 3D pose, preserving the other sampled
values. Native interpolation, source trimming, loop phase, undo, and
project saves use existing semantics. Linked track timing is only shown
within the parent/clip intersection; repeated display density is bounded.

This is a single native AVSM placement workflow, not Blender's independent
per-axis F-curves, camera/rig keying, or multi-object active keying.

