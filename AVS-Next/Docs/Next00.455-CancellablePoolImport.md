# Next00.455 — Cancellable Pool Import

- Pool media copies use bounded streamed writes and report actual bytes copied (250ms throttle). Cancellation stops at chunk boundaries and the writer is closed before cleanup.
- Per-import marker in the unpublished directory communicates cancellation across isolates. Explicit cancel, document replacement and workspace disposal invalidate publication and request cancellation.
- FFmpeg/ffprobe desktop process watchers poll every 100ms; cancel stops the owned subprocess, drains its pipes, and prevents subsequent fallback passes. PCM append and VFR spool loops check cancellation. No process-wide kill by name.
- Native Android/iOS and Apple channel/FFI calls and Rust inspection/mux jobs still finish before cleanup; these cannot currently be interrupted. If marker creation fails, publication is still blocked by the document lease but processing may finish normally.
- Existing project registration guard and VFR format unchanged. No early registration or lazy timestamp index in this update.
- Host Python fixture exercises actual FFmpeg termination independently; Dart tests are included for copy and subprocess cancellation, but require Flutter SDK. No real OS application build verified.
