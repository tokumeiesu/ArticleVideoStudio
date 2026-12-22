# Next 00.241 — MediaNativeQueueSequential

Exact base 00.240, Manager 3.57+, ABI 1. Common Flutter GUI unchanged; source migration only.

## Changes
- Reuse the common `frame_sequence::prepare/walk` and Foundation `ContinuousFrameOutputV12431` streaming architecture. `render_raw_queue` publishes one complete RGBA file using atomic rename, with acknowledgement by deletion. Android MediaCodec/MediaMuxer and the existing Apple AVAssetWriter callback read it as the producer runs. The existing PNG reader is retained for compatibility but no longer selected by ordinary native MP4 export. The desktop FFmpeg pipe is retained; macOS native fallback uses the same queue. The 4K frame itself occupies about 31.6 MiB; audio still uses a staged WAV, Android uses separate compressed track files before muxing, and GPU readback is still required.
- Producer/consumer errors signal abort, user cancellation uses the existing cancel file, and both jobs finish before cleanup. Android retries codecs only until a raw frame has been consumed, because later retries need a fresh render. Timeout 120 seconds for lack of handoff progress.
- Translate Foundation `AndroidSequentialVideoE9`: one MediaExtractor/MediaCodec, SDR flexible YUV output, crop/plane stride checks, BT.601/709 full/limited range conversion, chronological PTS, and bounded pending/current frames. Use source-resolution JPEG; fall back to existing MediaMetadataRetriever for rotated, HDR, unsupported or failing sequence.
- Adapt Foundation `AvsVideoSequence402` (persistent reader/pending-sample ownership) in Apple `AvsMediaVideo238.m`: BGRA AVAssetReader, actual CMTime presentation timestamps, hold previous frame, encode selected frame only; reset the spool and use existing AVAssetImageGenerator when necessary. iOS import uses this path; macOS import still uses FFmpeg.
- Both mobile paths sample the original presentation timestamps on the existing rational CFR AVI grid. No new forced 30fps or 1024px cap. This is NOT exact VFR storage or direct original-file playback; source frame geometry and device limits remain.

## Validation
See verification log. Portable Kotlin raw reader and YUV pixel conversion compiled/executed, portable C conversion compiled/executed; independent queue and irregular PTS reference checks; stage and Android runner tests; Manager exact-base application. Rust/Flutter/Android SDK/Apple SDK and actual GPU/codec integration not run. Full package regression not run.

## Remaining
Direct original video decode on all OS; true VFR timestamps retained through timeline and export; GPU zero-copy and hardware decoder integration; mobile native codec proof; multi-channel audio; on-demand Opus; long external-FX export.
