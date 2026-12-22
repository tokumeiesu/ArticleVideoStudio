# Next00.548 — Vulkan Physical Identity

Base: exact Next00.547. Desktop Vulkan still-image generation, no changes to the
shared editing GUI layout, model size policy, mobile ABI or CUDA/Metal runtime revisions.

- Use the pinned GGML device_id property only if a compile-time feature probe finds
  it. Join a unique reported PCI bus address with the Vulkan 1.1 physical device
  UUID using VK_EXT_pci_bus_info. Do not infer identity from device index, GPU name,
  model ID, or memory size. Missing, ambiguous or zero identities remain session-only.
- New Vulkan runtime identity548 revision; no deletion of old environments/models.
- Save only an unambiguous nonzero Vulkan UUID. Resolve the current ordinal before
  generation and repeat the check before publishing PNG output. No silent fallback
  when the saved UUID cannot be resolved. Explicit reset returns to automatic mode.
- Metal physical registry identity, normal LLM/Whisper UUID settings, multi-GPU
  distribution and per-device concurrent reservation remain unimplemented; existing
  conservative exclusion stays in force. A driver UUID is not a guaranteed immutable
  serial across all hardware/driver/OS changes.

Verification: 11 Python suites / 72 tests passed, including 4 new tests compiling
and calling the native bridge with simulated Vulkan/GGML headers. Two new Dart tests
are included, not run (SDK unavailable). Real Vulkan SDK/driver/model, pinned upstream
source build and Flutter/Rust/mobile builds are not verified. Pinned source full text
could not be inspected; the optional feature probe prevents requiring absent fields.
Existing OS adapter failure in web_capture_adapter.dart is outside this change.
