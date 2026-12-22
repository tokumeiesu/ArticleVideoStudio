# Next 00.613 — Niji Grid Brush

Fixed cumulative base 00.607. Source implementation only; Flutter/device execution not verified.

- Resources plus menu and Tool Settings: wrap an unrigged leaf Part in a static identity GridDeformer; preserve original Part UUID, local transform, sibling slot and texture payload. Grid axes are parent-local bounds, with 2–9 control points per axis via UI. Refuse existing bindings, advanced nodes, extensions and locked roots.
- GridDeformer Points edit: show the full model behind the lattice, Arm a parameter and choose its key, drag a single lattice point. The temporary drag shows the lattice; commit once on pointer release, then evaluate children. Pan mode is distinct. No dynamic, nested or depth/Welding deformation support. Grid key reset/fill/invert and interpolation use grid coordinate count, not Part mesh length.
- Circle Brush: fixed-at-drag-start weights `clamp(1-distance/radius,0,1)`, viewport radius slider, weighted local delta for each affected point, one save through existing key/base mesh transaction. No flow, axis-lock or upstream difference optimizer; normal Part editing still shows one Part.
- Sources: supplied nijiexpose vendor nicxlive core/nodes/grid_deformer.cpp (`setGridAxes`, `serializeSelfImpl`) and nijigenerate viewport/common/mesheditor/brushes/circlebrush.d (`weightAt`), tools/brush.d, panels/inspector/griddeform.d. Reimplementation, not byte-for-byte editor port. PathDeformer, physics, full-model Part editing and INP2 remain open.
