# Next00.625 — Niji Depth Skeleton

Editor-only DepthRigRoot / DepthBone support, using the actual INP1 node names and fields from supplied nijigenerate `ext/nodes/exdepthbone.d` (BSD-2-Clause; retained license in this directory), `doc/bone.md`, and `panels/inspector/depthbone.d`.

- Resources +: add DepthRigRoot under an ordinary Node; add DepthBone under a rig or bone.
- Bones inspector: Add Bone, Add Standard Skeleton (19 bones, upstream proportions; parent mesh world bounds with planar inverse transform; fallback bounds ±180 × ±300). Only empty skeletons supported to prevent duplicate bone names. Head and feet flags match upstream. No nonplanar ancestor transforms in the template builder.
- Rest inspector: head/tail/roll, hinge axis, lock flags, allow-parent flag. Rest coordinates are distinct from current pose transforms, matching upstream Rest edit action. Selected rig is drawn as XY rest lines over model preview (not in live output). This is not an interactive 3D bone manipulator.
- Grid/Path Inspector: Depth Bone Sources, drag/drop or menu, remove. Root bindings reference UUID and target kind; source settings preserved, defaults follow upstream. Influence Rule displayed, not evaluated. Existing target deformation keys and textures untouched.
- All changes use existing shared INP save/Undo/Redo. Extension-bearing and UUID-ambiguous files remain read-only for these new bone operations. Existing conservative topology/deformer guards remain (some operations are unavailable once a rig exists). No automatic re-bake, weighting/skinning, FK/IK, GPU computation, multilevel deformer evaluation or live playback expansion. Unknown existing source settings are preserved for supported edits; no unsupported transform interpretation.
- `Tests/niji625_reference.py` checks upstream structure and planar math; Flutter tests in `Flutter/test/niji625_test.dart` require Flutter SDK. No actual GUI, compilation or nijigenerate round-trip execution in this environment.
