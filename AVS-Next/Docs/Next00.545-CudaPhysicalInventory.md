# Next 00.545 — CUDA Physical Inventory

Base: exact Next00.544-LlmWhisperDeviceSelection. Manager 3.61 unchanged.

- Reuse the existing CUDA Driver/NVML UUID join for a read-only, bounded JSON inventory: CUDA ordinal, physical UUID, compute capability, dedicated free/total bytes. Retain the original tuple inventory and device APIs for existing callers.
- Normal desktop native still-image dock: explicit CUDA GPU picker, real sampled free/total memory, UUID selection retained in dock state, default reset. Requires selected and installed CUDA model environment. No model download or load for inventory.
- Resolve UUID against fresh CUDA inventory before generation; use corresponding memory sample and existing compute architecture guard and GPU completion proof. Recheck ordinal mapping before publishing the image. Reject invalid, missing, changed identity, CPU/other backend or video requests; no automatic fallback for explicit selection. Older requests retain previous behavior. The UI shows sample-time memory, not live use.
- Per-pool inference memory diagnostic now uses only outstanding reservations in the requested pool. Keep existing exclusive CUDA image scheduling; do not allow concurrent mixed backends without verified shared identity. No artificial model-size admission cap added.
- Scope: desktop Windows/Linux x64 CUDA still-image generation only. Existing ComfyUI ordinal selection, default ordinary generation, mobile paths and video remain unchanged. Explicit selection is not persisted across dock disposal. Vulkan/Metal memory inventory, ordinary LLM/Whisper UUID selection, multi-GPU model sharding, Manager and iOS Python work remain open. Existing supported CUDA arch list and visibility override refusal remain unchanged.

Validation: Python 6 new + 60 regression tests across 8 groups passed; native C++ test library compiled and executed with simulated GPUs. New Flutter tests included but SDK unavailable. Real driver, GPU model generation, Flutter/Rust build, APK/IPA not verified. Existing OS separation problems not addressed in this release.
