# Next 00.582 — Compile stability
Windows Manager 3.61 log: 8 fatal Dart diagnostics at four root locations; cargo check -p avs_ffi completed on the user's Windows host at 00.581. This hotfix changes the conditional decimals, invalid State.activate overload and missing callback else branch. Removes analyzer-reported redundant assertions/cast and migrates two Color.value uses. No feature additions or broad material SDK migration.

## Prevention
- Run `python -B Tests/dart_source_gate582.py` and `python -B Tests/startup556_imports.py` before packaging; the former is included in package_checks. These are focused source guards, not compilers.
- On an SDK-equipped development host, run `python -B Tools/release_compile_gate.py windows` (or host-compatible target). A missing SDK or any failure must prevent a compile-verified claim. Runs Flutter analysis/tests and Rust check/tests on copies. This is a developer gate, not a user manual source repair step.
- Manager 3.62 separately adds real Flutter analysis on the staged update before activating it when the portable Windows SDK exists. SDK missing/non-Windows is explicitly unverified. It does not install an SDK or bypass errors. The existing launch preflight remains enabled. Native builds and device tests remain distinct gates.
- Material SDK deprecation infos in the log are not fatal. A broad dependency/API migration needs a real SDK to verify; not performed here.

Current environment has no Flutter/Rust toolchain. Source regression and synthetic manager tests only; actual SDK gate deliberately fails for missing Flutter. No compile-verified claim.
