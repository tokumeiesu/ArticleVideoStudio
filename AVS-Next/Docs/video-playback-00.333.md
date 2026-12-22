# Next 00.333 — bounded parallel video decode and ordered GPU composition

- Keep the 00.332 four-session LRU, index cache, hardware fallback and exact source-time/PTS selection.
- Process up to four contiguous layers per batch. Resolve source/index and reserve decoder sessions on the renderer thread, before starting workers. Distinct cache-miss sources may decode concurrently using scoped threads. One job runs inline; same-path requests and over-budget jobs retain the exact serial path. Admission caps prepared RGBA payloads at 64 MiB (not a cap on total decoder RAM or GPU memory).
- Each result is keyed by index path, source stamp and frame ordinal; verify original media and index metadata again before accepting. GPU cache remains 128 MiB. No approximate frame substitution or layer reordering.
- Submit per-layer GPU commands in the original order. Each submit orders its uniform upload. Decode the next batch while prior GPU commands may still be executing, then wait before submitting the next batch to bound outstanding work. Keep waits for 3D mesh raster layers; wait at final readback and drain queued work on error. No partial output publication.
- Expose cumulative prefetched video frame and parallel batch counts through existing FFI diagnostics. Native GPU adapter and OS-specific acceleration paths remain unchanged. No cross-frame decode pipeline, zero-copy, new audio clock or same-source independent decoder sessions in this release.

## Verification
Host reference tests: `python Tests/video_batch333_reference.py`, `python Tests/video_playback332_reference.py`, modeling 328–331, timeline 327 and AI environment 322. FFmpeg CPU parity is not AVS GPU execution. Native test commands on a configured SDK:
```
cd Core
cargo test -p avs_core video_batch333_tests
cargo test -p avs_core serial_and_batched_pixels_match -- --ignored
cargo check -p avs_ffi
```
Flutter analyze and GPU/device testing are not run on the packaging host (SDK unavailable). Verify real simultaneous video playback on each OS before declaring runtime completion.
