# Next00.651 — Niji Memory Raster

Ordinary puppet placements in preview and offline export now use a scoped native
RGBA8 registry instead of temporary PNG files. `rawStraightRgba` is required by
the existing compositor, which premultiplies at sampling. Each lease owns a copy
of a 768x432 raster (1,327,104 bytes), with monotonically allocated tokens and a
32-frame global bound (40.5 MiB payload). Missing/released tokens fail closed;
no live-capture expiry, no project edits. The GPU uploads a transient storage
buffer and retains existing layer order, transform, opacity, and group scopes.

The export control directory still carries request/reply JSON and cancellation
markers; reply paths are now opaque memory tokens. The Flutter producer retains
leases through native acknowledgement or worker exit. No intermediate model PNG
files, no base64. PNG sequence output and encoder paths remain unchanged.

The new FFI entry points are retained by both Apple podspecs; other platform
adapters use the existing native library lookup. Rebuild Flutter and Rust together.
This is CPU-memory handoff, not GPU-to-GPU zero-copy or direct GPU skinning.
No performance measurement or native compile/device verification was available.

Verification: 44 independent Python reference/source tests (00.641–00.651),
5 Dart lexical delimiter checks. Updated Flutter mock-store tests and added
native registry/GPU tests (not executed without SDKs).
