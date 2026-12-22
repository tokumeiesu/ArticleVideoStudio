# AVS Next 00.927: PhotoCraft-style brush workflow

Reference: ArtCraft PhotoCraft source supplied in Downloads, NOTICE MIT OR Apache-2.0, especially docs/brush-parity.md and crates/ui-egui/src/panels/brush_settings.rs. Implementation and Material widgets are independent Flutter code. No PhotoCraft logos, textures, brush assets, or source were imported.

In the image editing workspace, choose Brush or Eraser. Open Brush Tip for size, hardness, angle, roundness, spacing and four procedural presets. The options bar provides opacity, flow, smoothing and independent pen-pressure switches for size and opacity; the picker includes independent pressure for flow. Mouse/touch keep pressure at 100%. The brush shape outline is rendered in image coordinates and follows the artwork transform. The same profile is used for interactive preview, PNG save, and supported direct painting on the front visible source. The source file on disk is not overwritten. Each existing committed stroke can be undone.

This release does not import ABR, advanced brush textures, scatter, dual tips, custom pressure curves, or tilt. Advanced reconstructed tips are limited to raster images and supported video frames, not 3D UV, clone/heal, or adjustment masks. No real pen hardware verification is implied.
