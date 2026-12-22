# Next00.543 — Linux CUDA Toolkit

Base: exact 00.542. Manager 3.61 unchanged. Source-only update.

- Linux x64: reuse a canonical CUDA 12.8/12.9 compiler, checking headers, nvcc version, and compiling/linking a CUDA kernel and cuBLAS sample. Try other detected versions if one fails. No execution of the sample is claimed; downstream runtime/model proof is unchanged.
- If no compiler passes, consider only version-specific cuda-toolkit-12-8 or cuda-toolkit-12-9 from the already configured APT index. Simulate first; reject removals and recognized NVIDIA driver/kernel package actions. Use exact candidate version, authenticated package verification, no recommended packages or removals. Show command and require explicit approval and OS authorization. No repository, key, driver or shell profile provisioning. APT solver state may change between simulation and installation; this is not an OS transaction rollback guarantee. No RPM/Arch automatic CUDA Toolkit setup in this release.
- Do not kill active APT installation on the app's batch cancellation; finish the system package transaction and stop later batch steps. Existing AVS runtime/model receipts are not replaced by SDK setup. OS-managed packages may remain after a failure.
- Connect common tool resolver to Diffusion, desktop Whisper and llama proof builds. Remove Whisper's old early nvcc absence rejection. Python proof workers independently resolve SDK path and version.
- Preserve the old single-device memory estimate API, while using a separate device-presence check for batch CUDA setup. Multiple NVIDIA GPUs no longer imply no CUDA hardware.
- ComfyUI upstream service uses adapter capabilities for GPU choices and mobile session checks.

Verification: fixture nvcc subprocess, filesystem and SDK header/version checks; Python regression tests and Manager exact-base apply/backup/duplicate rejection. No real CUDA compiler, CUDA hardware, APT privileged installation, Dart/Flutter/Rust or mobile builds tested. Existing OS branch in gpu_frame.dart remains; no OS separation test relaxation.
