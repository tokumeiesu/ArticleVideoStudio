# Next00.529 Mobile Native GPU Inference

Exact base: 00.528. Adds native mobile LLM GPU execution using the existing fixed llama.cpp b6500 source. No external ComfyUI, no runtime native code download on mobile.

- Android ARM64 CPU (API 26+) remains; separate Vulkan library requires API 29+ and the approved Vulkan build toolchain. Missing optional Vulkan prerequisites retain CPU-only packaging; a Vulkan build error is not silently accepted. APK provenance and SHA-256 verified. Rebuild APK.
- iOS embeds Metal shaders in the signed AvsLlama framework and keeps CPU ABI 274; new GPU ABI 529. Rebuild IPA. No unsigned executable downloaded.
- Mobile LLM accelerator settings select CPU or the platform GPU, reuse the selected GGUF, run a real-model probe and commit the choice only after success. Legacy records select CPU. Explicit GPU jobs do not fall back to CPU; model sizes are not capped. Existing context/generation limits remain (4096/512 tokens). The GPU path takes an exclusive inference lease.
- Native GPU jobs select a matching registered device and require a completed matrix operation with a buffer owned by that device, via the pinned scheduler callback. This is not hardware utilization telemetry or evidence that every operation ran on GPU. The callback may reduce performance. Cancel is cooperative (GPU kernel interruption is not guaranteed); scoped model/context/sampler teardown and failed output cleanup remain required.
- iOS ComfyUI park/stop tries remaining cleanup steps even when one fails. Failed park cannot resume; interpreter restart is still required after stopping a sealed session. Native desktop diffusion removes invalid/cancelled output.
- Existing desktop CUDA, native diffusion, ComfyUI and model/Registry integration remain. This does not make native LLM a general official ComfyUI Vulkan backend or complete Whisper GPU support.

Verification: controlled C++ ABI/device fixtures, Python mock/build provenance/HTTP/session regression tests, and Manager exact-base transaction. No real model on GPU, Android/iOS SDK build, Flutter/Rust compilation or device verification in this environment. Existing overall static check stops at duplicate_folder count assertion. Two outdated Android test fixtures corrected to reflect existing video ABI and argument contract; baseline failed both before this release.
