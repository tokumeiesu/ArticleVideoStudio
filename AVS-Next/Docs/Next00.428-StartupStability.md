# Next00.428 — Startup Stability

The 00.427 / Manager 3.58 device log confirms exact-base activation, shader staging, Dart analysis, and Rust release compilation. Windows Flutter assembly emitted a SkSL incompatibility warning for photo_tone402.frag, then MSB8066 / exit -1. That warning is a concrete compatibility defect, not conclusive proof of the entire assembly failure.

- The common GLSL runtime effect has no local array constructors, dynamic array indexing, loops or break; selective-color atlas addresses and gradient-map branches are explicit. Uniform ABI, modes, gradient stop behavior, color formulas and mask inputs are unchanged.
- Windows runner GPU registration and runner CMake append are idempotent; adapter change also produces a new workspace key rather than reusing previously mutated runner files.
- A Flutter test exercises actual fragment program loading, all 19 scalar uniform slots, all three samplers and an inversion pixel. Manager 3.59 invokes it before desktop native compilation on new input hashes. Full builds already execute the test suite.
- No feature additions or changes to project format. No silent disablement of adjustments, no bypass of exact-base checks. Windows runtime and shader compiler are not available in the packaging environment; actual startup is unverified.
