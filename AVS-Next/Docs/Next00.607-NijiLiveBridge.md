# Next00.607 — Niji Live Bridge

Base: Next00.606-InochiWorkspace. No DAW or workspace-default changes.

## Source analysis

- User `nijigenerate-main.zip`: D editor built on nijilive (forked from Inochi2D 0.8). `source/nijigenerate/ext/nodes` contains editor extensions including `exgriddeformer`, `expathdeformer`, `exdepthbone`, `exdepthmapped`, `excamera` and `expart`; `commands/model/set_deform_binding.d` uses named TRS bindings. `io`, `panels`, `viewport`, `commands`, `autorig` need further porting. The runtime is a separate dependency, not supplied as a complete standalone SDK in this editor ZIP.
- User `nijiexpose-main.zip`: native C++ / nicxlive implementation. `native/port/nijilive/model_io.cpp` reads INP1 JSON, textures and extension blocks. `native/src/scene/item.cpp` reads `com.inochi2d.inochi-session.bindings` and `.animations`; `native/src/tracking/package.cpp` defines Ratio, Expression, Event, Compound, External bindings. `native/tracker` contains the embedded tracking integration. Upstream `native/PORTING_STATUS.md` explicitly records incomplete migration and parity coverage; this update does not imply full upstream parity.
- Public nijilive reference: https://github.com/nijigenerate/nijilive/blob/main/source/nijilive/core/nodes/node.d (additive translation, Z rotation and sort; multiplicative scale). Third-party BSD license notices included. No branding assets or upstream binaries redistributed.

## Implementation

1. INP1 opaque extension payloads are exposed as read-only views, preserved byte-for-byte by existing edit admission. Known nijiexpose tracking/animation extensions are parsed, unknown extensions retained. Only linear RatioBinding input is evaluated; unsupported types are not executed. Source types are named blendshapes and bone position/rotation axes; input is currently manually simulated, not camera data. Range mapping, inversion, damping, output parameter-unit normalization supported. Animation extension metadata is read, not played.
2. Existing 2D workspace uses additional scalar linear bindings for XY translation, Z rotation, XY scale and Z sort. Preview-only edits never bake into the source. Sparse/nonlinear bindings and 3D rotations are not implemented.
3. Live and input docks have a 2D model performance source. Pick a puppet from the material pool; creates a standard looping `avs-live://` image source with `puppet607` metadata and source asset ID. No second scene graph or external window. Explicit start/restart only; retained decoded textures, fixed reference framing, transparent straight RGBA 768x432, bounded one-in-flight 33ms timer, cached frame for unchanged manual pose. Shared live capture registry feeds the existing preview/record/stream compositor. Stop or placement removal releases the producer. Active source uses a snapshot of the model, reload on restart; if the source asset ID has been replaced or deleted choose a new source. Live camera, face/hands, tracking network protocols, animation playback, audio-driven lip sync, physics, full GPU renderer parity are not implemented here.
4. The test producer refuses unsupported masks, blend modes, special nodes/constraints, and unsupported parameter bindings rather than transmitting a known-incomplete wireframe. Remaining renderer differences (tint/emission, depth, transform conventions and more) are not certified. No promise that a complex real nijilive model will render yet. INP2 remains unsupported. The initial 2D workspace remains the three docks of 606, with no separate editing project.

## Verification

`Tests/niji607_reference.py <nijiexpose ZIP>`: 4 independent Python reference/static checks pass. `Tests/puppet606_reference.py <inochi2d ZIP>`: 3 prior reference checks pass. New Flutter tests in `Flutter/test/niji607_test.dart` are supplied but not executed: no Flutter/Dart or Rust toolchain here. Actual GPU, model playback, camera and streaming are not verified. Exact-base packaging is independent of runtime certification.
