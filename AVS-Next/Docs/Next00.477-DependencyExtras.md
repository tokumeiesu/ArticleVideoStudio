# Next00.477 — Dependency extras

The `[extensions-auto]` desktop PyTorch resolver now accepts PEP 508 `package[extra]` requirements in the pure node roots and auxiliary constraints. It tracks the union of extras requested by roots and transitive dependencies, re-expands already selected releases when new extras become active, evaluates Python/platform markers for the base install and each selected extra, and backtracks when the resulting closure conflicts. The selected extra names appear in the existing approval text and are stored in the hash-bound wheel lock (`requested_extras477`).

Illustrative syntax (not real model package names):

```text
node-wrapper==1.0
[extensions-auto]
auxiliary-package[audio]>=1,<3
```

Acquisition, cached verification, graph planning and approved execution check the actual `Provides-Extra` and `Requires-Dist` wheel metadata, including transitive extra requests. An index/wheel discrepancy is rejected before the lock is published. No third-party imports occur during planning or acquisition. Existing ordinary and exact-pin modes retain the original validator. The fixed runtime cannot receive extras or be replaced. Direct URLs, source builds, undeclared extras, wheel layouts rejected in 00.475 and auxiliary-to-pure-root dependencies are still unsupported. Same 00.476 wheel and search limits; up to 16 requested extras per package. Desktop only; not a sandbox. No new AI model size cap.

Verification: `Tests/comfy_dependency_extras477.py` (5 cases) covers late extras union, markers, version backtracking, actual wheel acquisition/reverification, metadata discrepancies, lock alteration, and an approved PyTorch audio graph using a dependency activated by an extra. Offline index/download and product runtime bootstrap fixtures; no actual PyPI download or real music model inference. 19 related host regression scripts completed successfully, with 3 hardware-dependent skips. Flutter/Rust build and device UI not verified. Embedded Python runtime rebuild required.
