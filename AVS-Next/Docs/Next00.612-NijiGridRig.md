# Next00.612 Niji Grid Rig
Fixed cumulative base: 00.607. No changes to DAW or live input.

Reference: supplied nijiexpose-main.zip vendor/nicxlive.tar.gz, core/nodes/grid_deformer.cpp/.hpp (`setGridAxes`, `computeCache`, `sampleGridPoints`, `deformChildren`, serialization); supplied nijigenerate commands/binding/binding.d, panels/inspector/griddeform.d, viewport/common/mesheditor/tools/connect.d and Japanese GridDeformer tutorial.

- Static INP1 GridDeformer key offsets (row-major), bilinear sampling and boundary clamp; direct Part children only, no nested deformers, dynamic deformation, depth or welding. Preview changes are derived, not serialized. Numeric offset key editing in Tool Settings uses existing binding and undo/save path; no grid creation or direct grid-handle manipulation yet.
- Mirror horizontal/vertical offset components, Flip Deform and Symmetrize for uniquely paired local-X symmetric vertices. General spatial transfer and cross-node mirror remain unsupported.
- Internal edge flip for convex two-triangle patches with consistent winding; no change in UV or vertex coordinates. Not general Connect/Disconnect. Guard against authored rig dependencies.
- Live still rejects special node types; no claim of playback parity. Flutter SDK unavailable; new Dart tests not executed. Independent Python reference checks and package application are separate from compilation.
