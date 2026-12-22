# Next 00.934: PhotoCraft Native Brush

The AVS Image Editing workspace uses PhotoCraft paint directly: the 39 native definitions, procedural/sampled tips, live current stroke, final paint/erase, selection and PNG commit. AVS owns event handling, the layer file transaction and project Undo/Redo. The adapter copies straight RGBA to/from the stock renderer; Flutter receives its premultiplied display copy. One pending live render is scheduled per canvas, with stale outputs discarded while the last complete frame remains visible. The exact finished renderer output is used for both immediate preview and PNG encode.

## Provenance and licensing

- PhotoCraft local source: user-supplied Downloads photocraft-main, manifest version 0.24.6; upstream https://github.com/storytold/photocraft. The local archive did not identify a Git commit, so the retained per-file SHA-256 manifests identify the exact source.
- PhotoCraft compiled crates: paint, geom, color, raster; Rust sources are unmodified, included in Core/vendor/photocraft. See original NOTICE, ATTRIBUTION, MIT and Apache-2.0 texts.
- Dependency craft-libs pinned by PhotoCraft: https://github.com/storytold/craft-libs/commit/ed96b7f9fee5d4fd253993e61c8b157d76ac87ae, archive SHA-256 dd685be322abb76ca72582b77043ec1ddd107c1b737fff8c8dfadab0bda384d7. Included crates: tracked, ui-macros, cms. The CMS profile and Fogra data are unmodified and preserve the terms and attribution in the vendor NOTICE. The standalone Cargo workspace wrappers and the reduced CMS dev-dependency manifest are integration-only; originals retained as Cargo.upstream.toml. No branding, fonts, app GUI source or unrelated assets added.
- AVS owns the FFI and Flutter bindings; they do not copy proprietary app branding. Unsigned external executables are not invoked by the AVS brush.

## Limits

- This is the full source of the upstream paint renderer and its built-in brush implementations, not all PhotoCraft desktop menus or its OS input/UI layer. AVS exposes its existing shape/size/pressure/flow controls. ABR import and management, per-dynamics parameter panels, native tablet tilt/barrel controls, and separate mixer/clone tools are not added here. Other AVS workspaces' dedicated painting paths are unchanged. Documents edited through this bridge are RGBA8 as in prior AVS Image Editing.

The static Apple targets retain both Dart FFI symbols via their podspec link flags. Bundle verification checks for them; non-Windows builds/devices have not been exercised here.
