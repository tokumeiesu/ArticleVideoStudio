# AVS Next 00.495 — Mobile Dependency Closure

Exact base: Next00.494-MobileNativeCandidates (494).

## Changes
- The existing mobile one-tap/automatic upstream preparation now uses a combined dependency closure after the verified 00.493 pure candidate. Reuses the bounded `solve493` backtracking resolver; already bundled and staged pure distributions are fixed. Incompatible fixed versions cause rejection/backtracking instead of silently replacing them.
- Resolves release-specific Requires-Dist, extras and platform markers recursively, including native-to-native and native-to-pure edges. Filters universal pure or target-compatible native wheels; unresolvable wheel availability is explicitly reported. Prefers pure wheels at the same version, exact ABI over abi3 when applicable. The old 00.494 archive store is unchanged.
- On Android, hash-checks and structurally audits native wheel archives via 00.494, compares actual wheel metadata to the selected release, extracts into an independent data-only tree, checks namespace collisions with bundled/pure/upstream modules, compiles Python source for syntax only and inventories files. Newly discovered pure wheels use the same independent staging path. The previous candidate is retained on failure.
- Reports ELF dependency basenames not found in the staged tree, basename ambiguity and 16KB segment-alignment concerns. This is not a linker or import test: system and bundled library providers, SONAME, symbol resolution, linker namespaces and device page size still require a real loader check.
- iOS native wheels are locked as signed-build inputs (filename, version, URL, SHA-256, size); they are not downloaded, incorporated or signed in this release. Their metadata is based on the index until a signed-build pipeline audits the actual wheel. Pure wheels can be staged as data.
- All staged content remains non-executing, never added to sys.path; `runtime_ready=false`. No new AI model size restriction. Existing wheel/aggregate/solver resource limits remain. A compatible alternative that requires replacing an already staged pure package is deferred, not automatically substituted. Existing resolver can report an unavailable transitive package rather than optimize across all partially blocked solutions.

## Verification
- 13 new fixture tests: recursive closure, extras/markers, backtracking against fixed versions, missing dependencies, actual ARM64 shared-object cross-link/extraction, metadata mismatch, old candidate preservation, file tamper, namespace conflict, iOS input manifest, platform filtering, basename diagnostics and concatenated dispatch.
- 19 pre-existing Python suites (160 tests) passed. Host environment uses fixture index data and Linux Python; no live PyPI transfer or device execution.
- Exact-base Manager validation and backup checked separately during packaging.
- Flutter/Dart SDK not available here. UI and mobile build not compiled. Android NDK/device dynamic loading, iOS Framework build/signing, PyTorch, Vulkan/Metal, official ComfyUI inference remain unverified/not implemented. Desktop CPython rebuild is not required for this mobile-side change.
