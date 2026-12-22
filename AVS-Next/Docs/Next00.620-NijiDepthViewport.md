# Next 00.620 — Niji Depth Viewport

Base: 00.607 cumulative; preserves all 00.608–00.619 work.

* Select a GridDeformer or PathDeformer, disarm the parameter, then use the Depth / Adjust Vertex Depth icon in the existing 2D modeling dock.
* The control cage shows its zero-depth plane and authored depth values, using local coordinates. Yaw/pitch orthographic projection follows the supplied nijigenerate `viewport/depth/camera.d`. The display is not a 3D model render.
* Click points, Shift/add or Ctrl/remove selection; drag blank space for rectangular selection; drag selected points along the projected Z axis. Touch equivalents are provided in the toolbar. Reset selected Z is available. The camera has yaw, pitch, zoom and reset controls.
* Dragging uses a frozen projection and temporary depths. On release, one edit is submitted through the existing save/undo/redo path. Cancel discards the temporary values. Revision, edit permission, selected part and playback state are checked before commit. Arm is disabled for depth edits; procedural depth operations and unknown extensions retain the 619 protection. No texture or mesh mutation occurs.
* Based on supplied nijigenerate `viewport/depth/tools/directdepth.d` and `camera.d`; this is a single-node local cage implementation, not the full upstream multi-node/depth-operation editor. Front-view drag fallback uses pixel displacement divided by zoom rather than upstream's constant. No DepthBone, depth rotation baking, depth-map renderer, physical simulation or nijiexpose depth rendering yet. Camera controls are sliders rather than full upstream camera gestures.
* Added independent numerical/source contract tests and Flutter tests (the latter require Flutter SDK). Actual app compilation, widget tests, live drawing and cross-app round trip are not verified here.
