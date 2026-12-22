# Next00.474 — Comfy AUDIO Metal (experimental)

Exact base: Next00.473. Existing native generation / AI MIDI / ComfyUI dock and preset separation remain unchanged.

- Apple Silicon: the approved PyTorch custom AUDIO graph may explicitly select CPU or MPS. The existing fixed torch runtime, Apple Silicon admission, device trial, and disabled automatic MPS fallback are reused. The audio path has its own explicit opt-in flag and receipt checks. No other custom graph is admitted by this change.
- Each AUDIO waveform and LATENT samples tensor must reside on the requested device. A node must itself support that device; AVS does not silently migrate the node's model, internal computation or latent buffers. The MODEL/CLIP/VAE/CONDITIONING handles remain opaque; this is not proof that every internal operation uses the GPU.
- SaveAudio converts the final waveform to CPU PCM16, in chunks of at most 65,536 frames for file transport. The existing 180-second, 8–48 kHz, mono/stereo, one-WAV contract and SHA-256 verification remain unchanged. CPU compatibility is retained.
- An audio device mismatch or unavailable GPU fails the job without a CPU retry. Flutter checks the requested/actual device receipt before publishing results. Explicit wheel lock approval still applies. This is not a sandbox.
- Tests: `Tests/comfy_audio_metal474.py` runs an actual CPU torch graph, validates mismatched AUDIO/LATENT device and the approval/platform/no-retry gates (mocked runtime bootstrap), and includes a real MPS-only model/latent/audio/WAV test. The latter is skipped on hosts without Apple Silicon MPS. Flutter/Rust SDK/device testing is not performed in this Linux host.

## Actual music models
The official ACE-Step 1.5 API is documented at https://ace-step.github.io/ACE-Step-1.5/en/INFERENCE . The current AVS fixed desktop CPU/MPS torch and bounded pure-wheel custom loader cannot install all upstream dependencies, particularly arbitrary native wheels. This release does not claim to run ACE-Step, MiniMax-Music3, YuE2, HeartMuLa, Stable Audio, the full ComfyUI model manager or standard sampler. No outside server connection, fake model output, or automatic network dependency installation was introduced. CUDA/Vulkan and mobile custom AUDIO remain unconnected. Model capacity is not additionally capped by this change.
