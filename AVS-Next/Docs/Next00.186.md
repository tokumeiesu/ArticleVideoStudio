# Next00.186 — SceneHierarchyMaterial

## Legacy source correspondence
Foundation05.39 `StudioModelingPose451.cs` (`Change`, `ChangeGroup`, `ScaleOffset459`), `StudioModelingScene448.cs` (`ValidateParents486`, `ExpandPoses486`, `SetParent486`, `ClearParent486`, `DuplicateSelected`, `Paste475`). The old source uses quaternion world TRS, parent world deltas, rejection of shear, and explicit child poses overriding inherited changes. Next preserves its existing Euler serialization for compatibility; matrix composition and validated decomposition are used internally. No extra scene project or history.

## Implemented
- Scene parent/child links in ordinary placement metadata; initially limited to native AVSM siblings under the same timeline folder. Set/clear with world pose retained; child and descendant pose propagation, explicit child priority, cycle/depth check, atomic rejection on locked descendant or shear. Scene collection/property controls use shared selection order (last selected is parent). Selection of parent/direct children and parent name display. Timeline folder hierarchy is not replaced. Copy/paste/duplicate/split/folder snapshot placement remap internal links; removal or separation detaches invalid links, keeping world pose. Timeline/asset IDs unchanged.
- Common group XYZ translation/rotation, uniform and axis scaling, median/bounds/individual/numeric cursor pivots, world or active object local axes. Non-representable shear/reflection rejected. Cursor coordinate here is a per-operation numeric input, not the interactive persistent 3D cursor of the old editor.
- Scene GPU preview material mode, existing shared mesh pipeline: UV, face material properties, texture/normal/ORM maps, shader graph programs, global transparency depth order. Shared default studio lighting, no HDR or scene cameras/lights, not final rendering. Solid mode preserves previous behavior. Source data and decoded map budgets 128 MiB each; up to 32 objects and 65536 triangles. Selection highlight is solid mode only.

## Not yet equivalent
Camera/light entities, multi-membership collections, parent links across collections, complete integrated scene viewport and picking, direct object-mode modal world transform (currently group/property dialog), multi-mesh edit, 3D cursor UI/geometric snapping, full scene PBR/HDR/light render and F12, F9, scene GLB, animated scene poses, final timeline preview/export. Existing modeling tools need runtime and parity verification. No DAW migration in this revision.

## Verification
- 166 package/connection checks passed in this environment, including static integration checks and existing executable Python checks.
- `Tests/scene_hierarchy_reference.py`: 5000 independent numeric cases passed, not execution of Rust.
- Added Rust tests for matrix decomposition, parent chain/undo/copy/delete and material payload isolation/global transparent ordering, and Flutter command/request tests. No Rust or Flutter SDK here; these tests and compilation were not run. GPU and five-OS runtime not verified.
