# 00.944: FilmCraft captions and PhotoCraft stroke settlement

## FilmCraft
The local filmcraft-main.zip was inspected. The caption text panel is rebuilt in Flutter, with search/track controls above the cue well and style controls below it. The Rust CaptionStyle / CaptionAlign / CaptionAnchor excerpt is copied verbatim with a separate Rust import for serde; its defaults are used by the AVS recipe validator. Source and licenses in VendorFilmCraftCaption944. No FilmCraft binary, logos, fonts, GPU renderer or egui is redistributed.

AVS retains its shared timeline and text recipes. Local system faces are enumerated from standard OS font directories by their OpenType name table and used by Flutter's FontLoader only when selected. Project metadata stores the face's name, not its path or bytes. If the face is unavailable on the current device, AVS uses its standard fallback; an already rendered caption retains its pixels. Collection files expose their first face only. Installed font and angle-based two-color gradient, alpha, style strips and captions list are wired in. Full FilmCraft UI parity, dedicated subtitle track semantics, every typography/export control, and embedded/broadcast subtitle formats are not implemented.

## PhotoCraft
Local photocraft-main.zip SHA-256 fc9bc084d05954a90834071d2c60db6904070e1eef823e484cb68cc76e084fe4. Source reviewed: crates/ui-egui/src/canvas/paint_thread.rs (live worker, coalesced input and latest rendered frame) and canvas/strokes.rs. We retain AVS's already imported native brush renderer; no new PhotoCraft source is copied here.

Previously AVS always rendered every completed stroke again after the in-flight preview, even when the result corresponded to exactly the same points. It also repeatedly read identical source pixels and selection alpha. It now shares one readback per stroke and encodes the exact preview frame when available; if the release adds a point it renders the full native result instead. The image stays at native dimensions, and PNG persistence, revision checks and one undoable placement replacement are retained. AVS does not yet adopt PhotoCraft's editable tile store or incremental worker, and asynchronous disk/PNG work remains.

## 00.945: Graphic Text appearance in AVS captions

Reviewed FilmCraft docs/graphics.md, project/graphic.rs and graphics text-properties. FilmCraft ordinary Captions and Graphic Text are distinct tools. AVS exposes a subset of Graphic Text on the common caption clip:
- Text: selected range bold, italic, underline and strike through; face, alignment, tracking and line height.
- Appearance: fill on/off/alpha, linear gradient angle/offset, outer/center/inner first stroke, second outer stroke, background padding/radius, shadow color/distance/blur/angle and opacity.
- Transform: X/Y, uniform scale, rotation around the caption center and opacity, independently of clip placement.
- The compact preview uses the same renderer as PNG, and project metadata preserves the style plus editable range markers. Text sidecars strip those markers.

The released Rust module contains the cited FilmCraft appearance types verbatim. EgUi panels are not copied as executables; the three AVS groups are Flutter. Remaining: full per-character font, size, color, and stroke controls; editable multi-layer FilmCraft graphics, box text, nonuniform scale and pivot, animations/templates, and FilmCraft native composition. Caption preview is a still image of the caption, not the full Program composition. PhotoCraft changes from 00.944 are preserved unchanged; no new latency measurement in this release.
