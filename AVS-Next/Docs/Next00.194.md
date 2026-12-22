# Next00.194 — LegacySceneClosure

Foundation05.39 source translation, not an independent 3D editor. All scene data uses existing placement IDs, timeline folders, history, Flutter GUI and Rust/wgpu routes.

| Area | Ported behavior | Remaining limitations |
|---|---|---|
| Multi-mesh | StudioModelingPose451 EditAllGroup456/EditWorld: common world-space pivot, inverse asset and placement transforms, atomic commit | simultaneous modal drag and element overlay; topology/skin/modifier limits |
| Cameras/lights | StudioModelingSceneGlb453: multiple camera nodes into named existing camera presets, legacy area extras, standard point nodes; area and point position/power | not independent selectable camera/light objects; finite point range and spot not supported |
| Collection | StudioModelingScene448 Paths483/CreateCollection483/RenameCollection482/DeleteCollection483 and independent view/render flags | bounded registry, occupied collection deletion refused; hidden objects not necessarily included in scene GLB |
| Lighting | StudioModelingRender452 four-point area direct sampling, point distance attenuation in existing WGSL; existing directional shadow maps/HDR IBL retained | no area/point visibility rays or path-traced indirect lighting; fixed directional shadow volume; approximate BRDF scaling |
| Snap | StudioModelingCursor458.Place: orthographic empty-space placement preserving cursor depth | live transform snapping and camera empty-space placement missing |
| F9 | immutable before-state replay for vertex/edge slide, boundary extrusion, plane bisect, existing GRS/inset/extrude/bevel/cut counts | not every operation/parameter from legacy |
| GLB | multiple camera presets, area and point lights, AVS snapshot visibility metadata for exported objects | generic skins/animations, complete hierarchy/pivot preservation and hidden-object round trip incomplete |
| Animation | local key registration uses evaluated parent at actual frame | existing Euler interpolation and shared Bezier timing remain; axis-specific handles and legacy quaternion parity incomplete |

Existing source limits apply (32 meshes, 7 additional lights, 32 additional camera presets, 16 view layers). GPU/Flutter/Rust execution is not verified in this environment. Test source is included; package checks are static/reference checks. Move to DAW in the next development turn per user direction, retaining this outstanding 3D parity list; do not label the workspace fully equivalent.
