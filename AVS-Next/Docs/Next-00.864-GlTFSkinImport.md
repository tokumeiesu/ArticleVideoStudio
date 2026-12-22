# AVS Next .864: import Blender bone animation as an AVS asset

Use GLB/glTF import, then place the imported asset from the pool into the shared timeline. A supported file keeps one skinned mesh, up to four normalized influences per vertex, its connected bone hierarchy, inverse bind basis and one named Action. The importer converts rest-space transforms and sampled motion to editable AVS bone TRS keys. The ordinary timeline uses native Action duration; the project stores an independent AVSM copy. The source file stays unchanged.

Blender 5.4 Alpha reference: io_scene_gltf2/blender/exp/animation/sampled/armature/keyframes.py and skin export inverse bind matrices. The small synthetic fixture was created with Blender 4.5.15 LTS and includes non-axis-aligned rest bones, nonzero bone roll, mixed weights and animation of locations, rotations and uniform scale.

Supported scope: GLB or JSON glTF with embedded data, one skinned mesh and one Action using LINEAR/STEP TRS, at most 256 key times and 8192 resulting bone keys. External resources, skins spanning multiple mesh objects, morphs, CUBICSPLINE, reflected/sheared bone transforms, and complex scene-wide import are not supported. Quaternion rotation is sampled into AVS Euler keys, so between-sample paths are approximate. Bone and model translations are normalized with the rest mesh bounding box.
