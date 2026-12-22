# Next 00.652 — Niji Adaptive Raster

Preview and offline export use output-aware model raster density, retaining the 768×432 logical model frame and exact 16:9 placement. Sample dimensions are multiples of 16×9, between 320×180 and 1920×1080, reduced when the total requested puppet RGBA size would exceed 48 MiB. The process-local registry independently enforces 32 leases and 128 MiB of registered pixel data. The fixed-size FFI remains available; a sized FFI entry point is linked on Apple platforms.

The existing wgpu composite renderer reuses one grow-only puppet upload buffer. Each layer's queue submission precedes the next upload, maintaining layer order. The buffer is dropped on a non-puppet render and on renderer destruction. The source token still owns immutable straight-alpha CPU pixels until render completion. No model or project format changes.

This is not direct GPU skinning or cross-GPU zero-copy. Flutter still rasterizes textured meshes and reads RGBA; FFI copies and GPU uploads remain. Live capture is unchanged. The model raster cap is Full HD even for higher-resolution exports. The budget applies to registered raster pixels, not total process RAM or VRAM. New Flutter tests and a native GPU mixed-size/blend-order test require SDKs and a native adapter and have not been executed in this environment.
