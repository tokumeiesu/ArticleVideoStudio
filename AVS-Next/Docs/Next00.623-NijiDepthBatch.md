# Next 00.623 — Niji Depth Batch

Fixed cumulative base 00.607. Retains 00.608–00.622.

Select a supported depth-mapped Grid/Path, arm a parameter, open **Depth → All Deform Keys**. Yaw follows X, pitch follows Y for 2D or X for 1D; initial parameter value is zero rotation and each side uses its own range. Preview any existing grid point; existing set keys are kept by default. The explicit replacement checkbox permits rewriting them. The entire edit uses one model-copy transaction and the existing revision-guarded save/Undo route. No new format; standard INP1 deform bindings, original geometry, textures, depth metadata and unrelated bindings retained. A grid with no missing keys is a no-op unless replacement is enabled.

Compared with upstream `commands/depth/bone.d` all-keypoints refresh, this is a limited single-cage CPU bake based on 00.622's projection, not the GPU DepthBone skeleton/weights/runtime. At most 256 grid keys and one million coordinate values per binding; existing unsupported extension/rig constraints remain. Dialog recomputes the batch synchronously, so large supported models may have noticeable preview latency. If a default value is not a key, interpolation of surrounding generated keys need not yield exact zero deformation there. No live renderer expansion. Python checks are numerical/source reference checks; Flutter tests included but not run without SDK.
