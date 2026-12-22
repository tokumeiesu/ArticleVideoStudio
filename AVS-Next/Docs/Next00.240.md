# Next00.240 — MediaStreamingPipeOpus

Exact base 00.239. Media-first, no separate OS GUI.

* Foundation `Source/Common/ContinuousFrameOutputV12431.cs`: port its bounded sequential FFmpeg stdin, stderr drain, cancellation and watchdog pattern to Rust `mp4_pipe.rs`. Reuse `frame_sequence::prepare/walk` without PNG intermediates: RGBA readback -> FFmpeg stdin. Windows/Linux and macOS with FFmpeg; Apple native fallback and Android/iOS still use previous PNG path. A failed codec retries the same requested codec with a fresh render. A 120-second lack of frame progress kills the child. Audio is still a staged WAV/RF64, not a direct GPU surface or AAC stream. No full-sequence RGBA allocation.
* Foundation `StudioCompressedPcm379.cs`: reuse Next's paged PCM mixer from 00.237. Shared packet decoder preserves Opus pre-skip/EOS. Ordinary Ogg Opus metadata counts samples with no PCM accumulation. Playback decodes to a private temporary PCM file, reads 64 KiB pages, and deletes the cache on normal drop; disk size and preparation delay remain. Crash remnants may require cleanup. Pitch, analysis, MIDI/plugin freeze and FX limits unchanged. Compact WAV/RF64 -> Opus conversion no longer has the old whole-file RAM limit; import registers correct duration metadata.
* Preview playing timer 125ms -> 16ms, still one outstanding render per preview and serialized GPU work. This removes the deliberate 8 Hz scheduling cap, not proof of 60fps.
* Native codec builds and integrated execution remain unverified. Direct original-video decoding, exact VFR timeline, mobile streaming MediaCodec/AVAssetReader and GPU zero-copy remain open.

Verification: independent FFmpeg stdin test on H.264 30/120fps and HEVC 25fps, actual output tracks/count/duration/decode; five-platform staging test. Rust paged-vs-memory Opus regression added, not run without Rust SDK. No claim of real hardware codec execution.
