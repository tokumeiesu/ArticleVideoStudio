# Blender View3D vector tool shelf and material slot ordering

The ten Blender Authors' original toolbar meshes in blender_tools844.dart are
unmodified VCO bytes encoded as base64, from Blender 5.4.0 Alpha,
commit 5192fc68e7a5496bbb1892722459146870dbc61c. All ten bytestrings were
checked against the corresponding Git LFS SHA-256 and size at that commit.
The distributable source is included in the Dart file in its original binary
format. Blender source resources and tooling are available at
https://projects.blender.org/blender/blender/src/commit/5192fc68e7a5496bbb1892722459146870dbc61c/release/datafiles .
The editable source asset is release/datafiles/icons_blend/toolbar.blend at
the same commit. Original copyright Blender Authors. See
ThirdParty-Blender-Toolbar-GPL.txt (Blender GPL), with AVS under GPL-3.0-only.
The AVS Flutter parser and UI implementation are independent Dart code.

The baseline supplies Select, Edit Box Select, Move, Rotate and Scale; Edit
shows Extrude, Inset, Bevel, Loop Cut and Knife in Blender source sequence.
All enabled cells dispatch existing mesh commands for mouse, tap and focus.
Some operators need selected vertices, edges or faces; inactive controls
are visible but disabled. The shelf does not imply full Blender mode/tool
parity. Separate per-workspace timelines were not added.

Material-slot up/down reorders non-default slots and remaps triangle slot
indices. Colors, PBR parameters, textures, UVs and mesh topology retain their
values, including editable spline material mappings; non-destructive Boolean slots cannot be reordered until their live
operand is applied or removed. Uses existing history/commit path.
