# Next 00.739 — Connected Physics GPU Batch & INP2 BC7 Preview

## Connected Physics GPU batch

- Adds a shared-device wgpu RK4 compute solver for independent `SimplePhysics` drivers.
- Each topological dependency layer is submitted as one batch (up to 32 drivers). Anchor poses and dependency ordering remain canonical CPU operations.
- GPU state is read back once per dependency layer because the next layer must evaluate anchors from the updated parameter outputs. This is not a no-readback physics pipeline.
- The renderer timeline explicitly opts in. Editor/model-test sessions remain CPU by default; missing native symbols, unavailable adapters, invalid packets, or GPU validation errors return to the existing CPU RK4 solver.
- The compute path uses f32 while the canonical reference path uses Dart double precision. Real-device numerical parity and performance remain unverified; CPU fallback remains the compatibility path.

## INP2 BC7 preview

- Adds bounded BC7 block decoding through the pure-Rust `bcdec_rs` decoder.
- Preview accepts self-describing DDS DX10 payloads using `DXGI_FORMAT_BC7_UNORM` (98) or `DXGI_FORMAT_BC7_UNORM_SRGB` (99), single 2D texture, one array layer, non-cubemap, up to 4096x4096 and 128 MiB decoded RGBA.
- The INP2 `TEX_SECT` schema defines texture `format` and opaque `data`, but does not define separate width/height fields. The preview therefore does not guess dimensions from raw BC7 blocks; raw block-only payloads without a dimension-bearing container remain preserved but not previewable.
- Top mip is decoded to straight RGBA8 for Flutter image preview. Remaining mip levels are validated for payload bounds and ignored for the editor preview.
- Original BC7 bytes are not rewritten during preview. Unsupported containers, DXGI formats, arrays, cubes, malformed headers and truncated blocks are rejected with a warning while the model data remains intact.

## Verification boundary

- Added Rust unit tests for DDS metadata, block decoding output size, unsupported format, dimension mismatch, truncation and limits.
- Added Flutter tests for DDS metadata validation and physics batch admission.
- Added source-reference checks for the FFI, GPU solver, CPU fallback, preview loader and five-OS shared integration.
- Rust/Flutter compilation, WGSL validation, actual GPU execution, device numerical parity, real BC7 model samples and performance measurements require the user's build/runtime environment and remain unverified here.
