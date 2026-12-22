# Next00.581 — DeckCraft Image Endpoints

## Changes
- Existing `deckConnector573` placement links can target native non-connector shapes or ordinary image assets with positive u32 dimensions in the same slide. Text, charts, tables and SmartArt use the existing image-backed recipe. Background and generated subtitles are excluded. Unknown dimensions are rejected. The shared evaluated preview uses the aspect-fitted rectangle for both straight and orthogonal connections, including animated position/scale/rotation. Hidden/missing endpoints hide the connector. Existing copy/remap, undo, and routing bounds remain in use.
- Eight outline presets added to the shared AVSV model, Dart editor/gallery, AI schema and PPTX import map: double_wave, ribbon2, ellipse_ribbon, ellipse_ribbon2, vertical_scroll, horizontal_scroll, arc, circular_arrow. Six ribbon/wave/scroll presets export as editable Office presets with the existing outline-difference warning; arc/circular_arrow stay raster exports. These are simplified filled outlines, not full DrawingML path/stroke/adjustment fidelity.
- No new chat, workspace or timeline. PPTX connector site export remains limited to existing axis-aligned rectangle conditions; newly supported image endpoints are not promised to retain connection ids in Office. No manual routing or secondary chart axis added.

## Verification
- 110 DeckCraft source/reference tests, 3 subtitle and 3 SDK import tests passed in this environment. Shape coordinate parity checked by the existing gallery test, plus 3000 independent fitted rectangle cases in deck581_reference.
- Added two Rust and two Flutter runtime tests, not run: toolchains unavailable. No runtime GPU, Office, AI inference, or five-platform builds verified.
