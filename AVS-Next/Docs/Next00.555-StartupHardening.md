# Next00.555 — Startup Hardening

Exact base: Next00.554-ComfySavedGpuIdentity. The supplied Windows log confirms 553 → 554 activation after the 553 launch failed. Preserve 554 saved-GPU routing and the existing Manager 3.61 exact-base contract.

## Fixes
- Move the Comfy frontend preview HTTP verification into its existing dart:io host. Resolve undefined HttpClient; bound request, headers and body waits and always force-close the client. Keep loopback-only, direct proxy and genuine HTTP status checks.
- Replace ambiguous nested nullable indexing in MediaAnalysisDock with typed metadata helpers. Reject missing or malformed legacy subtitle/analysis metadata rather than casting it in build; no modification of saved project data. Keep selected clip checks for subtitle edits and publication.
- Await AivisHub and mobile video model availability inside existing try/catch scopes. Release exclusive inference leases via the ChangeNotifier subclass; preserve idempotent release and notification semantics.
- Address all 53 warning locations reported by the supplied Flutter 3.50.2 / Dart 3.14.2 analyzer (including redundant assertions, dead code, unused imports/state/private encoder and the Windows adapter unused local). Preserve public encoder arguments, active GPU frame acceptance and platform-specific adapters. New analyzer output not available; this is not a claim of a clean analysis.
- Leave Material library deprecations and incompatible newer package versions for a separately verified SDK migration; no speculative mass package replacement, dependency upgrade or analysis suppression.

## Verification
- 63 Python unittest cases passed across selected startup, saved GPU, frontend, Aivis, memory, subtitles, playback, GPU output, journal, iOS, long ASR and preset regression suites. Some are source-contract or reference tests, not Flutter runtime tests. Existing source assertions were updated to match the refactored expressions, not removed.
- MP4 reference tests passed for three actual FFmpeg encoding configurations and the Kotlin WAV parser.
- Added Flutter tests for real preview status/tampering, old/malformed metadata, and exclusive lease notification. Flutter SDK unavailable in the packaging environment; these Dart cases and whole-program analyzer/build are NOT executed. Windows and all other OS real hardware builds/runs and real AI GPU inference remain unverified.
- Manager 3.61 verified source and exact-base delta candidate with its own delta_update and next_series functions before distribution.
