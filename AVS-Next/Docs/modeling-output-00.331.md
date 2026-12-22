# Next00.331 — Blender output properties and native camera output

Scope: finish the basic modeling-to-PNG workflow, not a full Blender renderer. Reference: https://docs.blender.org/manual/en/latest/render/output/properties/format.html (Format: X, Y, Percentage).

- Output tab in the integrated modeling Properties: format presets, X/Y resolution (1–1920 each), percentage (1–100), resulting pixel dimensions, PNG and F12. Empty-scene properties also expose the output fields.
- `scene_output_v1` is an independent folder property, validated and committed by Rust Core with the existing revision, lock, undo and redo checks. Old projects default to 960×540 at 100%. Camera switching does not change it.
- F12 sends actual dimensions to the existing GPU renderer. Camera perspective/orthographic projection uses the requested aspect ratio. The camera preview uses the same dimensions reduced to at most 960 pixels on the long side (rounded to integer pixels); picking uses that exact preview aspect. Free-orbit and timeline compositor retain the existing fixed 960×540 path.
- The GPU renders directly to the requested color/depth textures. Unaligned rows are copied through a padded GPU buffer and packed before straight-alpha conversion and RGBA readback. No CPU enlargement. Alternate-sized targets currently allocate per frame; the fixed editor target remains cached.
- Output is still an RGBA PNG, not EXR, animation export, Cycles or a new render engine. Empty scene F12 still requires renderable mesh assets. Rendered size is bounded to 1920 per axis. Video timeline scene layers are unchanged and will be addressed during rendering consolidation.

## Validation
Host arithmetic and source checks: `python Tests/modeling_output331_reference.py`. Includes 5000 dimension/ray cases, row pitches for 1920 widths, and connection checks. Existing 330/329/328/327/322 host suites retained. Native Rust tests `scene_output331_tests`, `camera_output331_tests` and Flutter `test/scene_output_test.dart` added; native execution and GPU hardware test are not performed in the packaging environment.

## Basic modeling end-to-end real-device acceptance
1. Open a new 3D workspace; select the scene, Cube, Camera and Light. Test G/R/S, axis locks, cancel, Undo/Redo.
2. Add a second mesh, change its shape in edit mode (vertex/edge/face, extrude, inset and bevel), then save the mesh; verify both objects in the scene.
3. Set material color, roughness and a light; enable rendered preview. Select camera, use Num0 and lock camera to view; move it and undo once.
4. In Output properties select 1920×1080, 50%, then F12; save PNG and check actual dimensions 960×540. Repeat 1080×1080 and 1080×1920 at 100%; camera view and exported framing should agree. Check transparency and unaligned rows. Reopen project and verify settings; switch cameras and undo/redo output changes.
5. Verify normal timeline movement to 0, expanding nested folders, playing media and basic project save/load are unchanged.
