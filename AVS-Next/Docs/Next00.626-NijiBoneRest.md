# 00.626 — Niji Bone Rest

Fixed cumulative base 00.607. Extends 00.625 editor-only DepthRigRoot / DepthBone.

- Select a rig or bone, enter Points / Rest mode. Tap an endpoint to select a bone; drag a round head or square tail in XY. Uses the model's fixed world frame and inverse rig matrix. Temporary overlay during drag, one shared document save at release, cancellation discards. Z, current transform, child bones and baked keys are unchanged. Pan mode disables edits.
- Grid/Path Inspector > Depth Bone Sources > Influence Rule: maximum influences, radius scale, minimum radius, Gaussian/Linear falloff; each linked source has Weight, Depth Offset, Depth Scale, Rotation (degrees in UI, radians on disk). Preserves existing fields and other bindings. Weight nonnegative, depthScale >= .01, normalized rotation. Max influences 1..64 is an editor validation bound, not an upstream hardware limit.
- Fields use native nijigenerate names, no new model format. See upstream ext/nodes/exdepthbone.d and commands/depth/bone.d (SetDepthBoneRestCommand, applySourceSettingsJson, applyRuleJson). Existing extension-bearing models are guarded by 00.625 restrictions.
- Rest endpoint editing is an AVS editor adaptation, not full nijigenerate pose gizmo parity. Does not recompute skinning, FK/IK, constraints, per-bone multiplier maps or baked deform keys; upstream GPU packet pipeline not connected. No live runtime change.
- Tests: Python reference/source checks and Flutter test source. Flutter SDK not available in authoring container; no actual Flutter compilation or GUI test claimed.
