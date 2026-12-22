# AVS Next .858 – Bone Location, Rotation and Scale

On the shared timeline, select a skinned mesh and bone. In Skinning / Pose switch between Location, Rotation and Scale, use XYZ values, then use I or the key diamond to record all nine values together. Alt+I deletes that frame. The same per-key interpolation and neighbor navigation introduced in .857 are retained. Parent-local translation and non-uniform scale are evaluated with local Euler rotation, including downstream bones, shape keys and downstream modifiers. The rest graph and Basis are unchanged. Rotation-only .857 files retain their animation and use identity translation/scale for old keys.

Static GLB/glTF writes joint translation, rotation and scale while keeping inverse bind matrices in rest space. Animated skeleton GLB/glTF is rejected explicitly rather than losing keys; save AVSM instead.

Reference: Blender 5.4 Alpha source/blender/editors/animation/keyframing.cc 317–341: location, rotation_euler, scale paths. AVS keeps its current Euler order, interpolation and AVSM limits; scales are positive 0.25 to 2.0 and location from -2 to 2 in mesh units. Independent channels, Action/NLA, animated IK, Blender import/export parity and additional Euler/quaternion modes are not included.
