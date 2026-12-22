# 00.409 — PhotoCraft clipping-aware hit routing

Reference: PhotoCraft `crates/engine/tests/it/clipping_semantics.rs` (one common base placement per chain). AVS uses its own existing `photo_clip_base_v1` and composite plan's last clipping scope. No project schema changes.

- Direct play-view brush footprint routing checks the member's source alpha AND its base's independently transformed source alpha before selecting an editable placement. Zero-opacity or missing base cannot expose a clipped member. Visible unsupported/locked surfaces still stop painting; transparent parts can fall through to an actually visible lower placement. Adjustment layers remain non-paint targets.
- Central image canvas Move auto-select uses the same base-coverage rule; base lookup by placement ID rather than shared asset path. Zero-opacity isolated groups are excluded. Explicitly selected layer transforms remain possible outside visible alpha.
- Source alpha sampling is clamped bilinear at texel centres, as in the GPU compositor. The central canvas retains the existing 128×128 hit thumbnails, so thin edges remain approximate. Direct paint uses decoded source alpha and a 960×540 routing footprint. Quantization of tiny opacity values, unsupported video/vector/mesh alpha, nested canvas transforms, and play-view ordinary rectangular selection are not upgraded here.
- Existing clipping structure, document storage, shader and export remain unchanged. No RGB-channel adjustment upgrade in this release.

Tests: `Tests/photocraft409_reference.py` independent math and static wiring; `Flutter/test/photocraft409_test.dart` actual Dart helper and brush routing fixtures added, not executed without Flutter SDK. Native build/device verification pending.
