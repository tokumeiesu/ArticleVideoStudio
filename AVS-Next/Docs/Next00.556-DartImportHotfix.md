# Next00.556 — Dart Import Hotfix

Exact base: Next00.555-StartupHardening, manifest SHA-256 `222921b1f2fd23752c418657f6baad3302fd98081ca62be7cf18506ed4362bf6`.

The 00.555 Windows startup log reports two undefined_identifier errors for JsonEncoder in the mobile ComfyUI approval dialog, no Dart warnings, and successful Rust Core compilation. Restore the explicit dart:convert import; preserve both existing approval JSON expressions, GPU selection, and HTTP probe logic. No change to SDK or platform GUI contracts.

Add a compile/constructor smoke test to Flutter/test and a focused Python SDK import regression guard covering common GUI, Dart tests and OS adapters (467 Dart files; including part owners). The latter is a token-level guard, not a Dart analyzer, and does not establish full type correctness or detect every possible import error.

Executed successfully: startup556_imports (3), startup555_regression (4), comfy_frontend_host482 (8), comfy_saved_gpu554 (17, mock GPU APIs). Flutter SDK not available in this environment; the new Flutter smoke test, full Dart analyzer, OS builds and real GPU inference remain unverified. Keep Manager 3.61's existing preflight enabled. Do not reinstall 00.555 over 00.555.
