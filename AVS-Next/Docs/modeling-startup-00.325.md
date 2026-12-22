# AVS Next 00.325 — Startup scene and Blender workbench layout

Base: exact Next00.324-BlenderContextAndSharedMaterialActions. Legacy reference: Foundation05.39, user screenshots 1–20 and tutorial transcript (chapters 2–13). Reference manual: https://docs.blender.org/manual/en/5.2/editors/3dview/introduction.html and https://docs.blender.org/manual/en/3.0/editors/3dview/startup_scene.html ; gizmos https://docs.blender.org/manual/en/latest/editors/3dview/display/gizmo.html ; shading https://docs.blender.org/manual/en/dev/editors/3dview/display/shading.html .

## Startup contract
- On first 3D workspace entry of a newly created empty project, automatically create one ordinary timeline Scene folder with Cube, stored camera and point-light settings in one native create_mesh_placement transaction. The pre-existing implementation omitted the folder creation even though its test required it; fixed at the Rust Core command, not with a special timeline lane.
- Camera uses the existing SceneRender default position (0,-6,3), rotation (63.4349488,0,0), perspective/FOV 60. Light uses the real extra_lights[0] point source, at (3,-1,2.5), strength 1, 700 W, with the previous primary directional light disabled. These are AVS's existing coordinate/render conventions, not an exact Blender factory file.
- No unsolicited cube is added to a loaded existing or nonempty project; one uniquely identified scene folder is rebound when entering the modeling workspace. No repeated cube creation after deletion or undo within the same project session. Explicit Add > Mesh works even with no scene selected; selecting Add when no folder creates a scene folder atomically. Empty bound folder stays a grid with camera/light guides, no central creation button.
- Camera/light rows in integrated outliner represent the stored folder render data, not fabricated Node IDs. Clicking opens the matching real settings; light context menu disables that light, camera context menu enters camera view. They do not yet have independent placement/object identity, so arbitrary camera add/delete and Blender-style object transformation for them are not claimed. Light add reuses the existing seven auxiliary slots; this is the pre-existing renderer limit, unrelated to AI model capacity.
- Camera guide orientation follows Blender Z-up to stored mesh Y-up mapping (x,z,-y), Euler Rz Ry Rx, perspective and orthographic camera geometry. Light guide shows position for point/area lights; directional guides are direction indicators. Guides are overlay lines (not depth-occluded). Actual camera and point-light settings are consumed by the existing camera GPU render path; local mesh shading remains its existing approximation.

## UI/command correspondence
| Blender location | Avalonia reference (WorkspaceWindow.ModelingFix54.cs) | Next route |
|---|---|---|
| Header mode/selection | mode selector, vertex/edge/face | MeshEditor.setMeshMode; existing element commands |
| View | viewMenu446 / Camera451 / Fit56 | MeshView axis presets, six directions, Home; camera GPU view / Numpad0 |
| Add | addMenu446 / Add446 / AddAux451 | existing createModelingPrimitive; real scene light slot settings |
| Object/Mesh | object context and edit commands | sceneCommand, meshCommands, startModal, geometryEdit |
| Render | legacy render F12 | renderSceneCamera (existing actual GPU camera request) |
| Pivot | legacy pivot menu | existing boundsPivot (median/bounds only) |
| Proportional and snap | toolbar toggles | toggleProportional/modalSnap |
| Shading/overlay on right | shadingBar473 / overlay481 | chooseViewportShade, overlayGrid and real guides |
| Left rail | Tool474 | select/move/rotate/scale and existing edit geometry operations; knife in face mode; no modifier shortcut on left |
| Right navigation | axes, camera, orbit, pan, zoom | ModelingAxisGizmo, MeshView, existing GPU camera view |
| Outliner/properties | refreshProperties451 | existing project hierarchy, ScenePosePanel, SceneRenderPanel, MeshEditor material/UV/modifier controls |
| AVS-specific folder/import/export | existing shared asset workflow | consolidated into Scene menu; retains actual D&D and file operations |

Single header in local mesh workbench; compact inactive GPU switch moved to viewport bottom corner. GPU scene mode retains its existing specialized control row. Sidebar initial 19%, upper tree 38%; separators stay resizable. Existing user layouts preserved; recognize exact prior stock tree (four docks) and exact compact three-dock variant (horizontal 82%, left vertical 81%), not arbitrary customized layouts. If another old split persists, reset only current 3D workspace via workspace menu. Shared timeline, previous context menus, AI setup and model capacity policy untouched.

## Verification and remaining gaps
Python host reference (3 cases, including projection and source wiring), independent 5000-case legacy camera reference, 5000-case modal reference, 5000-case hierarchy reference, and 00.322 environment regression (5 tests) passed. Six original legacy files compared by SHA-256 to handoff. Dart lexical delimiter check only, not analyzer/compiler. Added actual Rust startup/undo/redo test and Flutter empty viewport/shortcut/world-basis/layout tests; SDKs not available here, not run. No actual UI screenshot, native build, or OS runtime claim. Remaining work: true camera/light scene objects with selection/transform/deletion, multi-camera management, full Blender gizmo/menus and iconography, object-space vs mesh-local operation parity, viewport depth-correct auxiliary overlays and full scene lighting, and actual device validation.
