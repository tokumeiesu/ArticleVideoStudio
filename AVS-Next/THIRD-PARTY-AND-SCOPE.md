# Licensing and third-party boundaries
GPL-3.0-only applies to AVS original code for which the project can grant permission. LICENSE-AVS-ORIGINALS-GPL-3.0-only.txt is the verbatim license for that scope, not a relicensing of the parent repository, third-party material, or unidentified material. Existing SCOPE.md records the earlier verified scope. Third-party copyright and conditions stay intact.

## (b) Known license and notice mapping
- Niji tracker: ac76c322aedd62740eee01c3ea1c528f7de51f6c; keep BSD-2-Clause in vendor/nijitrack/LICENSE.nijitrack inside the source ZIP. Eleven original source/header files match. Three files (SDL camera/preview and Windows keyboard) differ from upstream. The embedded bridge replaces CLI/OSC with a host frame queue and includes adapted upstream inference and mirroring; original notice still applies to the underlying code. The embedded provenance record describes local SDL events, permissions, host setup and build adjustments. MediaPipe C API 12 headers and Apache-2.0 text match commit 6d31f1ebc3284db74d211d62bdc4f0a0c29ea120. Its two bundled float16 v1 models match their official URLs and retain the model-specific Apache notice. Keep the Halide notice separately.
- Packaging 25.0: 14 modules and 3 license texts exactly match upstream. Retain notices from its separate archive.
- FilmCraft / PhotoCraft / craft-libs / JIZURA: retain their original notices and upstream records. FilmCraft gradient offset is a local departure from v0.21.1. PhotoCraft ICCs retain CC0; face weights have an independent BSD-3-Clause notice. PhotoCraft RAW/RLE fixtures exactly regenerate from AVS synthetic-test code. JIZURA gallery is generated through its documented upstream MIT renderer; residual browser muxer call sites do not by themselves ship that library.
- DeckCraft blank PPTX: AVS generated it with python-pptx 1.0.2. Seven entries, including the thumbnail, match the upstream default scaffold. Its upstream MIT text is retained at Docs/third-party/python-pptx-1.0.2-LICENSE.txt.

## (c) External access only
ComfyUI/OpenUtau loaders and voicebank / SDK dependency references do not relicense or imply inclusion of downloads. This does not apply to explicitly bundled Niji model files and headers.

## Source fixture and matched build files

Tests/fixtures/niji618_groups.psd regenerates bit-for-bit from the AVS fixture functions (640 bytes). The nijitrack macOS patch matches the old context of all three hunks at the documented upstream revision. The AVS host wrapper and patch adaptations are documented in the embedded provenance; keep the terms of any copied upstream material.

The following archived nijiexpose files match the indicated upstream commit byte-for-byte. Their common BSD-2-Clause license is additionally reproduced in Docs/third-party/nijiexpose-fixed-BSD-2-Clause.txt.

- [CMakeLists.txt](https://github.com/nijigenerate/nijiexpose/blob/d28508968a1bf9cd07b13bd4c3bfa1e5e52a2340/native/tracker/CMakeLists.txt) — BSD-2-Clause, unchanged
- [Linux.cmake](https://github.com/nijigenerate/nijiexpose/blob/f1f4c900e00150cbe42bece78e0913540662c452/native/tracker/Linux.cmake) — BSD-2-Clause, unchanged
- [LinuxSource.cmake](https://github.com/nijigenerate/nijiexpose/blob/6d4620023c89efe329e2e86d9ae9297e0bce7d82/native/tracker/LinuxSource.cmake) — BSD-2-Clause, unchanged
- [NijitrackSource.cmake](https://github.com/nijigenerate/nijiexpose/blob/59615dfdbcc9ab84a75e4c857d1dad17402fdc8b/native/tracker/NijitrackSource.cmake) — BSD-2-Clause, unchanged
- [WindowsSource.cmake](https://github.com/nijigenerate/nijiexpose/blob/bfec23fccc3d23bffdda7d3d80fb6b7ce466dd8b/native/tracker/WindowsSource.cmake) — BSD-2-Clause, unchanged
- [patches/enable-windows-cache.ps1](https://github.com/nijigenerate/nijiexpose/blob/1316b587e89c689012aa2c6fbb9e90d0930df91c/native/tracker/patches/enable-windows-cache.ps1) — BSD-2-Clause, unchanged
- [patches/linux-cache.cmake](https://github.com/nijigenerate/nijiexpose/blob/59615dfdbcc9ab84a75e4c857d1dad17402fdc8b/native/tracker/patches/linux-cache.cmake) — BSD-2-Clause, unchanged
