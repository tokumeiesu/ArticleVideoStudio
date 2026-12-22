# 00.599 Vocal Streaming Preview

The existing single workspace vocal job publishes verified PCM phrases with their absolute 960-tick-per-second source offsets. Desktop batch receipts are read during the host lifetime; identical phrases at different offsets are routed independently. Cached and mobile / speech phrases use the same callback. The earlier standalone audition remains available.

The transport holds an ephemeral, bounded (32 MiB) job-scoped phrase collection. Normal non-repeat playback can consume it via the existing Core pre-fader lane transaction, resampling to 48 kHz by linear interpolation and preserving trims, parent bounds, and the Core mixer. Newly arriving phrases are heard in future blocks only; already buffered or passed time is never rewritten. No provisional audio enters project JSON, undo, autosave or export. A complete render continues to commit after playback stops. Superseded/cancelled jobs and project replacement retire the transient collection.

Scope: one active generation, dedicated vocal audio lane, no clip speed/fade/audio-disable/chord-follow override, no configured lane insert, no loop or external preview FX/instrument chain. Unsupported cases retain completed-render playback and independent audition. No pitch or vibrato authoring in this release. Full real-time inference, concurrent voice jobs and device latency measurements remain open.

Validation: Python vocal reference suite including real substitute-host process tests and new source/5000 coordinate reference cases; DeckCraft, SDK import, source guard, subtitle, audio preview and editing regression suites. Three Flutter tests added; actual Flutter/Rust/C# compilation and physical playback not available in this environment.
