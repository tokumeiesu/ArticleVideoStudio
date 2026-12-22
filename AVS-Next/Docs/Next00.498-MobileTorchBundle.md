# Next00.498 — Mobile Torch Bundle

00.497 exact base. Android only: integrate already-built, explicitly trusted Android ARM64 CPython 3.14.10 wheelhouse into the existing app-owned CPython asset at build time. No PyTorch mobile wheel is supplied, and this revision does not compile PyTorch from source or enable ComfyUI inference. No downloaded native code is silently activated. iOS build and signing path remains unchanged.

## Build input

Supply a wheelhouse containing a genuine full Python `torch` wheel (not Android AAR, LibTorch-only or ExecuTorch) and every applicable default/transitive Python dependency. Target Android API 26 or older compatible Android wheel tags, ARM64, regular cp314 or compatible abi3. Native wheel validation checks ELF type/CPU, dynamic dependency names and 16 KiB load segment alignment. The wheel must contain `torch/_C...so`, `libtorch_python.so`, `libtorch_cpu.so` and `torch/__init__.py`. These structural requirements do not prove that the Python binding actually works. `Requires-Dist`, markers, extras and `Requires-Python` are checked against the supplied set. The supplied wheelhouse must contain one version of each dependency; no source builds or wheel downloads are performed. Unsupported wheel layouts (including .data, .a, .pth and collisions) fail the build. ELF loader, RPATH, symbols and dependencies require device testing.

From the canonical AVS Next root, with trusted wheel artifacts in one directory:

```powershell
python -B .\Adapters\Android\torch_bundle498.py C:\path\to\wheelhouse
$env:AVS_NEXT_ANDROID_TORCH_LOCK498 = 'C:\path\to\wheelhouse\lock498.json'
# Launch Universal Manager from this environment and select Android build.
```

The lock is created exclusively (does not overwrite an existing lock); review the SHA-256 and origin of every wheel before building. The existing Manager inherits environment settings when launching its builder. No change without an explicit environment variable. An invalid/missing lock specified explicitly fails rather than falling back. On Linux set the same variable to an absolute path before launching the builder. All wheel paths are relative to the lock's directory; the input is a trusted build-time artifact, not a registry download. Do not treat lock generation as provenance verification.

The build merges the checked site into a separate subdirectory of the existing CPython asset and hashes each file. The editor interpreter never adds it to sys.path. The Android ComfyUI dock's diagnostic button `APK同梱PyTorchを検査` runs the existing disposable app process, verifies the bundle and performs real import/Tensor checks. No success is reported for a missing bundle or failed import. Android's same-UID process is not a security sandbox. The optional package asset has bounded storage (2 GiB aggregate, 512 MiB per entry, 30,000 entries); this is not a model size restriction. Normal CPython-only and voice asset limits remain unchanged. Large optional bundles can increase startup/verification time and may run into APK/build-tool size limits.

## Verification in development container

New Python tests: 10 passed (real cross-linked ARM64 ELF fixture, not PyTorch). Existing focused regressions: 37 passed (native closure 13, JNI/iOS probe 14, real Linux CPU Tensor probe 10). Kotlin JVM host test compiled and executed the actual asset extractor using a 33 MiB fixture and verified reuse. Android NDK/SDK, Flutter, iOS SDK, genuine mobile PyTorch artifacts and mobile hardware unavailable here. No APK, iOS signing, mobile import, GPU or official inference verified. All previous functionality should be device-regression tested. The full historical suite was not rerun for this revision.
