# 00.396 — PhotoCraft Live Gradient Layers

## Implemented
- Layer > New Fill Layer > Gradient: adds an ordinary image placement inside the focused photo document. Transparent original PNG, rendered PNG and recipe are committed in one Core edit with revision and size validation; undo removes the complete addition. No project data is written on failed Core validation. The UI cleans up unregistered files.
- Double-click gradient layer thumbnail or use its context menu to reopen the effect editor. The same saved recipe can be recalculated, disabled, or flattened using the existing effect stack. The fill follows the material's common transform.
- Layer > Layer Style > Gradient Overlay: applies the classic RGB8 ramp to the existing RGB channels, retaining source alpha and selection coverage. It is separate from the fill operation.
- Linear, radial, angle, reflected, diamond: two RGB endpoints, endpoint alpha, angle, scale, center offset, reverse, strength. Existing recipes load with defaults. No new ABI or OS-specific GUI.

## Reference / differences
Inspected the user-supplied PhotoCraft `crates/compose/src/gradient_fill.rs` (ramp/geometry), `crates/compose/src/effects/paint.rs` (`gradient_units` and `gradient_t`), `crates/engine-core/src/cmd/gradient_fill_cmds.rs`, and `crates/engine-core/src/layer_style/gradient_overlay.rs`. The new implementation follows the five gradient geometry types, with classic two-stop interpolation over the whole source rectangle. It is a bounded CPU RGB8 effect and caches the result as a PNG; it does not implement PhotoCraft's complete Fill data model, independent opacity stops, midpoint editor, color management, dithering, whole-pixel snapping, arbitrary stops, blend modes, or on-canvas gradient handles. Gradient creation uses a default black/white fill and subsequent editing in the existing effect panel, not the original modal dialog. Existing direct drawing restrictions for layers with unflattened effects remain. Full backdrop adjustment layers, smart objects, PSD, and pixel free transform remain open.

## Verification
- Base 1,425-file manifest checked using Manager next_series.verify.
- New 39 static wiring checks and 2,000 independent mathematical reference cases pass; 13 older PhotoCraft static/reference scripts pass; six GPU static/reference suites (22 tests including FFmpeg host 8K PNG) pass.
- New Rust atomic creation test and Dart gradient tests added, not executed (SDK absent).
- Full package_checks.py stops at line 60 (same drawCanvasArtwork static assertion in 00.395 and 00.396); later checks not executed.
- Flutter/Rust compilation and device operation not verified. No Manager changes.
