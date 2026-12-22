# AVS Next 00.942: FilmCraft caption feature comparison

Reference: ArtCraft Team's local filmcraft-main.zip, version = "0.21.1"; SHA-256 e30a713b4b50a182937ad3a0bd429e405555f53ef58738bbef7ed06e263dc172. FilmCraft software is MIT OR Apache-2.0. Sources checked: docs/captions.md, crates/project/src/caption.rs and crates/ui-egui/src/panels/text/captions.rs.
AVS independently implements these behaviors; no FilmCraft code, logos, runtimes or fonts are redistributed.

| FilmCraft operation | AVS 00.942 scope |
|---|---|
| Add, search, edit text and timing, split/merge | Root timeline captions: create, timed text list, seek, restyle, start/end, split, contiguous clip merge on the same lane |
| Move, trim, lock, duplicate, copy/paste/undo | Existing AVS timeline placement tools; no FilmCraft ripple overwrite semantics |
| Track style and preset actions | AVS stores per-clip editable recipes; named presets saved, edited and removed locally. Applied to a selected clip, not the whole track |
| Font, face, size, position, alignment, margin, spacing and outlines | Generic families, weight, size, anchor, alignment, margin, line height, outline color, plus backgrounds and gradients. Not the FilmCraft font catalog |
| SRT / WebVTT | Plain UTF-8, sorted non-overlapping segments, absolute times, atomic import; root captions only in export. No rich WebVTT cue/voice/layout data |
| Broadcast / project interchange | No SCC/MCC/STL/TTML/DFXP, .fcproj, speakers, rich markup, or dedicated caption track metadata and sync lock |
| Preview / burn-in | Existing AVS shared rendered image compositing with stored caption text and recipe |

FilmCraft executable was not run; this is not complete FilmCraft parity.


## Follow-up 00.943

The normal video export form supports preserving the painted subtitles, a separate SRT or WebVTT along with burn-in, or a clean picture plus those text files. It honors the output range, skips hidden or muted root cues and combines overlapping cues non-destructively. A direct entry point uses the existing PlayView position and scale gestures for a selected subtitle. MP4 embedded timed text, special caption track and broadcast formats remain unavailable.
