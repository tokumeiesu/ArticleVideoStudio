# Next 00.256 — AivisProductionTetoProbe

Exact-base 00.255. Settings remains the sole environment catalogue. The feature's talk-voice check can request a missing dependency and retry.

- Port the existing Foundation `StudioSpeechProvidersR141ifix14a.AivisSession` managed engine lifetime. Share the 255 installer receipt verifier, private loopback startup, and PCM check between setup and production. No external endpoint accepted; the Python subprocess owns the temporary engine and processes a bounded IPC protocol. The engine is reused for a conversation job, then released. Closing stdin stops the engine on cancellation; Windows/macOS real process teardown has not been tested. No arbitrary URL from the GUI. Store the approved Python path only after a successful Aivis setup/recheck. Existing 255 installations need a one-time setup recheck, which uses the installed archive/runtime if valid.
- Connect Aivis talk catalogue, synthesis, speed and gain to the existing mixed-provider dialogue, Opus conversion and atomic timeline publication. Aivis remains desktop-only. The existing VOICEVOX worker is unchanged. Aivis's own HTTP protocol is used solely inside the AVS-owned process session. CPU mode; actual model initialization may access the network as in 255.
- Copy Foundation `AvsBundledWorkersR141ifix5/PythonVoiceR117/teto_speech.py` byte for byte. Port `StudioTetoSpeechR141ifix14c.Prepare/Test341`: prerequisite setup, sealed VOICEVOX/OpenUtau/Teto receipt validation, fixed short Japanese prosody probe, verified stereo PCM and a bound probe receipt. No new dock, no normal Teto speech provider yet. This is speech-like UTAU synthesis, not an official Teto speaking model. Existing voicebank, phonemizer and renderer dependencies retained; actual official voicebank synthesis not verified.
- Remaining: AivisHub catalogue/install, normal Teto speech, singing transfer, all mobile speech and AI runtimes, embedded CPython provision and dependencies, stable-diffusion.cpp setup, actual LLM/ASR execution, GPU/NPU, general install cancellation/recovery. Abrupt host death and the entire installer process tree cancellation are not guaranteed. No official downloads or target SDK builds run here.

## Verification
- `Tests/environment251_reference.py` through `environment256_reference.py`: passed, fixture binaries/models except real host tools specified in test output.
- `Tests/environment256_teto_reference.py`: passed, actual copied worker and score conversion, fixture CORE/host, PCM and sealed-bank tamper check.
- `Tests/internal_ai_policy.py` with original handoff and Source: passed.
- `Tests/embedded_python_runtime.py ../Source/Common`: 16/16 host validation ABI cases; does not prove embedded setup.
- `Tests/platform_adapters.py`: 6/6 staging only.
- `Tests/package_checks.py`: timeout 12 seconds, 193 PASS lines; not a full pass. Flutter/Dart/Rust/target SDK compilation and device tests not performed.
