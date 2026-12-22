# AVS Next 00.608 — Niji Resources

## Distribution contract
Fixed cumulative baseline: exact canonical Next 00.607 (NijiLiveBridge). Produce the next cumulative release directly from this unchanged baseline; do not require intermediate revisions. Universal Manager ZIP update format and SHA-256 admission are unchanged. This first cumulative archive contains only the 00.607→00.608 changes. It is not a full installer or an update for a different starting manifest.

## Reference analysis
Original supplied nijigenerate-main.zip, `source/nijigenerate/`:
- `panels/resource.d`: Resources as unified entry point, icon-tree + view output, lower add-resource menu and persistent resource layout metadata.
- `widgets/output.d`: compact parameter controls, icon tree, independent detail views, horizontal resource packing.
- `panels/inspector/node.d` and `part.d`: grouped translation, degrees rotation, scale, sorting and part material fields.
- `commands/parameter/param.d`: signed/unsigned 1D/2D presets and insertion of the center key for symmetric ranges.
- `ext/param.d`: groupUUID and parentUUID metadata; existing vendor metadata remains unchanged on save.
- `panels/viewport.d`: selection and interaction scoped to the viewport.

The Flutter implementation is an independent UI adaptation, not a bundled D/ImGui editor or a replacement of the model runtime. Theme follows AVS. No complete GUI or native format parity claim.

## Changes
- Default 2D workspace remains exactly the three existing docks. An unmodified three-dock grid with no saved split tree or explicit sizing overrides migrates to the stock narrow pool / wide editor / bottom timeline. Custom layouts are preserved.
- The unified 2D dock no longer exposes a folder selection button. Menubar, Resources, compact parameter grid and canvas remain mounted for empty, loading and failed models. The initial empty UI includes no dummy model or editable phantom nodes.
- A single selected timeline folder wins. Selecting a puppet inside the existing focused folder preserves that scope; otherwise its immediate parent is used. An ordinary media selection never redirects the scope. If no selection or retained focus exists, a single available folder is used; multiple folders are intentionally not guessed. Dropping a folder selects and binds it. Model creation and image append still require a real editable timeline folder. Save and create use the same target resolver, plus existing revision and path checks.
- Resources holds parameters and nodes together, tabs for individual panels, dismissible inspector overlay, resizable divider and narrow-screen overlay. Menu actions connect to existing model creation, export, undo/redo and view controls. Parameter and node creation use the existing revision-guarded Rust asset replacement path. The new shared UUID allocator avoids known node, parameter and group UUID collisions.
- Model viewport uses the undeformed document as its stable framing reference and supports frontmost triangle selection (not texture-alpha hit testing). Inspector uses grouped XYZ display, XY scale, degrees for rotation Z; unsupported translation Z and XY rotations are read-only. Material slot and mask info is read-only; unsupported rendering stays explicitly marked. No pretend animation or masking editing controls.
- Existing Inochi2D/Niji INP1 payload and extensions remain byte-preserved on ordinary edits. 00.607 nijiexpose live input is unchanged. No new INP2 or advanced nijilive rendering support in this revision.

## Validation and limitations
`Tests/niji608_reference.py` contains independent folder policy, source wiring and original nijigenerate source checks. `Flutter/test/niji608_test.dart` adds actual Flutter regression cases (including empty dock desktop/mobile sizing, folder resolution, model ID collision and viewport hit testing). The Flutter SDK is not available here, so those tests have not executed. Existing 606 reference fixtures and 607 reference checks execute independently of Dart. No claim of a Flutter compile, real GPU render, or full interoperability.
