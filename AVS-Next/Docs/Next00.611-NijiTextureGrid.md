# 00.611 Niji Texture Grid
Fixed cumulative base: 00.607. Retains 00.608–00.610.

Source references: supplied nijigenerate `viewport/common/mesheditor/tools/grid.d`, `panels/inspector/griddeform.d`, `panels/inspector/pathdeform.d`, `panels/parameters.d`, `commands/binding/binding.d`. Grid mesh construction is distinct from a GridDeformer node. The latter and PathDeformer runtime evaluation are not implemented here.

- Existing texture decoder supplies selected Part image to the vertex editor. The live dragged vertex positions drive textured triangles and wire overlay. Texture display can be toggled. Masks/unsupported blends are wireframe; no claim of full compositing. Only selected Part is shown in this mode.
- Grid construction creates conventional rectangular mesh and UVs for a standard, unrigged quad; it refuses existing dependencies or nonstandard topology. Presets 2/3/4/8/16 subdivisions.
- Armed Part key actions include Invert and Nearest/Linear interpolation. Explicit bounded linear fill uses actual axis distances, does not extrapolate or overwrite authored keys; this is a conservative AVS fill operation, not full nijilive sparse/cubic interpolation. Both-axis candidates are averaged. One document transaction.
- Retains INP1 storage; textures/extension tail are preserved. No INP2, persistent GridDeformer/PathDeformer evaluation or format creation, full mask rendering or full reference UI parity.
- Python tests are independent reference/source-wiring tests. Dart tests require Flutter SDK; native build and device tests not performed in this environment.
