# Next00.285 — MobileWheelPreparationPythonAdmission

Exact base: Next00.284. Minimum Manager 3.57. Foundation05.39 reference.

## Implemented source paths
- Reuse `StudioLockedWheelE11c.DiscoverAsync/AcquireAsync`, the unchanged `avs_dependencies_e11c.py` resolver, `_wheel_check` and desktop `dependency_setup.py` admission routines. Flutter shared settings now routes Android/iOS to a data-only mobile wheel preparation path. No external Python process or server on mobile.
- Fetch metadata and wheel bytes using Dart HTTPS with standard certificate validation, fixed PyPI hosts, no redirect, request/response limits and cooperative cancellation. Metadata requests are driven by actual bundled CPython marker evaluation. Legacy 600000-byte per-wheel, 32-package, pure py3-none-any policy; no native NumPy/Torch wheels.
- Explicit lock approval before fetching wheel bytes. Verify metadata identity, exact file, size, SHA-256, archive entries/CRC/internal tags and dependency closure. Atomic lock publication only after full closure validation. Reuse verified cache offline; damaged cache can be fetched again. Completed wheel files retained if acquisition stops; partial current file is not published. No third-party import, custom code or native wheel execution on mobile.
- Desktop PrivateWorkflowJob execution (except plan-only operations) uses the shared inference admission ledger's exclusive slot with a minimum RAM-headroom check; unknown third-party peak allocation is not measured or guaranteed. NumPy/PyTorch native setup uses the existing owned-process cancellation path. No new independent GUI or external runtime.

## Verification
- Ten new Python host fixture tests including dependency closure, corrupt recovery, no import, rejected executable/native/startup entries, traversal, SHA mismatch, unsafe URL, link and unapproved execution.
- Eight existing targeted regression suites passed, including local C ABI for Android-style bridge and persistent iOS-style bridge with new resolver dispatch, and all-five-OS adapter staging fixtures. See verification-00.285.log.
- No Flutter/Dart/Rust SDK build, live PyPI request, real mobile device TLS, or actual NumPy/PyTorch setup/cancel UI verification. No full-suite run. Mobile dependency execution remains unconnected; the exclusive desktop guard does not enforce arbitrary Python memory ceilings. GPU/NPU/Windows+mobile diffusion/OpenUtau mobile renderer remain unfinished.
