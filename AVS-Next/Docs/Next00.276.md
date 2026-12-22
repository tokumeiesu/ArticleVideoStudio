# Next00.276-iOSBundledVoice

Base: exact Next00.275-AndroidBundledVoice (928 manifest files). Scope: environment setup, iOS device ARM64/iOS 16+, CPU-only VOICEVOX.

## Implementation
- Copy old Manager AppleKit `apple_ai_bundle.py` unchanged and `apple_voice_bundle.py` with optional cache directory and preservation of upstream privacy manifests. Reuse official release metadata, archive/dictionary verification, notices and iPhoneOS framework selection.
- CORE 0.16.4, linked ONNX Runtime 1.17.3 per Foundation AppleVoice342 (not Android 1.23.2), dictionary UTF-8 1.11. Official metadata SHA-256 where present. Legacy exact ORT asset without upstream digest uses HTTPS identity/length and first-use local hash, not an independently published checksum. The old fallback is retained deliberately; build log and receipt identify it.
- `voice_build276.py` stages the three Frameworks, checks device Mach-O, dependency closure, install names and bridge exports, dictionary/notice/resource manifest; attaches before signing. If prerequisite acquisition or link fails, stop iOS build rather than publish a supposedly complete voice runtime. Build host macOS; Windows Apple cross-build still not connected. Bundle remains unsigned; user signing pipeline must sign nested frameworks. No device-side executable downloads.
- Common `Core/native_voice/voice275.c` retains ABI275 for Android and adds `AVS_VOICE_LINKED_ORT` to call `voicevox_onnxruntime_init_once` for iOS per StudioAppleVoice342, and uses `os_proc_available_memory()` for iOS model budget. Same session, metadata, query, synthesis and cleanup logic. No model retained after a request; singleton ONNX library remains initialized. Native synthesis cannot be interrupted mid-call; cancellation discards output after return.
- iOS adapter opens packaged AvsVoice Framework, verifies immutable bundle resources and uses packaged dictionary directly. Unlike Android, corrupted signed dictionary requires reinstall/rebuild rather than device-side repair. Existing common Dart VVM setup, fixed hash, resume, two-speaker test, speech/Opus/material workflow apply automatically when ABI available. Settings remains the only common setup entry. No new dock.

## Verification
- `Tests/environment276_ios_voice.py`: 10 tests PASS, includes Linux compilation of actual common C bridge with linked-ORT fixture (no load_once symbol), metadata/WAV API, cleanup, busy and invalid data; fixture XCFramework layout/privacy, cache, resource hash, dependency and failure checks.
- `Tests/environment275_android_voice.py`: 8 PASS (fixture native CORE, Kotlin/JVM dictionary).
- `Tests/environment273_ios_whisper.py`: 7 PASS (fixture API).
- `Tests/environment274_mobile_llama.py`: 9 PASS (fixture API).
- `Tests/platform_adapters.py`: 6 PASS (staging/dispatch/static tests).
- `Tests/flutter_lifecycle_guard.py`: 3 PASS (static guard).
- Official Apple CORE/ORT/VVM acquisition, iPhoneOS SDK link, signing, real synthesis, memory query, Dart/Flutter/Rust build, complete regression suite, and device execution NOT tested. Third-party redistribution audit not certified. No claim of actual five-OS synthesis readiness.
- Remaining: Aivis native mobile, OpenUtau/Teto mobile, singing conversion, other OS/GPU diffusion/Torch, mobile wheels, all AI scheduling/memory and installer cancellation, Windows Apple cross-build.
