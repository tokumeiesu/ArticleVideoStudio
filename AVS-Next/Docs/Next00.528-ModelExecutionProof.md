# Next00.528 — Model Execution Proof

Exact base: Next00.527-GpuInferenceBridge, source SHA-256 `cf20ff71d9d084823ac06d9f24b503d765d598bf6d943dd1a98f0ffd992cd04d`.

- Linux x64 CUDA 12.8 candidate dependency profile, metadata/hash/ABI gates, isolated environment and GPU verification; actual wheel downloads and GPU execution not tested. Linux ARM64 excluded from this candidate.
- Persist explicit GPU preference after successful switching; preserve requested GPU and require environment repair if its verified installation is missing. No silent CPU fallback.
- Desktop official history projection: completed successful outputs only, session nonce, path/type/size/mtime validation; connect to common media pool registration.
- User-approved SD 1.x checkpoint trial: actual official prompt, matching successful history and uniquely named 256x256 PNG, header and decode validation. This is model execution evidence, not evidence that all ops ran on GPU. No checkpoint bundled or downloaded automatically.
- Official worker idle unload flags after last queued/running job, desktop/mobile integration. Actual VRAM release not measured; missing upstream contract is reported. Trial monitoring stop does not cancel the job; use official GUI.
- Vulkan and iOS Metal actual inference remain incomplete; native C/C++ adapters preserved. Full Manager bidirectional integration and iOS Python restart not completed.

Verification: 147 Python unittest cases and five resume scenarios passed, including 5 new GPU/history cases and expanded desktop HTTP fixture. Dart workflow test added but not executed; Flutter/Rust/native builds and physical device inference not tested. Existing full static audit fails at duplicate_folder assertion on both 00.527 and 00.528; no relaxation.

Manager 3.61 exact-base delta; use ZIP update without extracting. runtimeVerified remains false.
