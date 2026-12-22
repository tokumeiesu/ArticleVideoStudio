# 00.847 Blender-style Scene object transform

Blender 5.4.0 Alpha commit 5192fc68e7a5496bbb1892722459146870dbc61c references:
source/blender/editors/transform/transform.cc, transform_mode_translate.cc,
transform_mode_rotate.cc (axis cycling, translation, view rotation, modal
confirm/cancel, precision). This is an independent AVS implementation.

In the GPU 3D Scene viewport, select an AVSM placement in Object Mode.
G moves on the view plane, R rotates around the view axis, S scales evenly.
X/Y/Z constrains the operation and repeating that axis cycles World, Local,
and unconstrained. An active gesture can enter a number; Enter/left click
commits and Esc/right click cancels. Temporary changes use the same native
operation as the eventual commit, but do not modify the shared project.
Shift gives precision while dragging; Ctrl steps move/rotation/scale.
Touch users use the same Blender vector buttons, axis gizmos, and
numeric panel with axis, orientation, confirm and cancel. Existing camera
and light constraints remain in effect. Animated placements whose
evaluated pose differs from base remain editable through the animation
key controls, not this base transformation workflow.

Scope: no plane lock via Shift+axis, trackball, or matrix-shear support.
Mesh Edit Mode and the shared timeline continue to use their own existing
tools. Commands extend the current schema with an optional vector, not a
new project format. Existing projects and commands remain compatible.

