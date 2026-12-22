# Next 00.729 — Niji Advanced Editing & GPU Integration

- Keyed Path Transform evaluates a transient candidate document while dragging; persistent keys are written only on commit with revision and selection guards. Define is still limited to unrigged paths. Alt/touch Select child mesh enters existing mesh editor with the nearest vertex selected; no new dock.
- Large mask source geometry may use consecutive PMDD batches in one coverage pass, bounded by 32 masks per Part and 256 overall. Masked body and special-blend splitting remain disabled.
- Read-only vertex Storage Buffer variant reuses the existing 848-float (3392-byte) layout. Device capability and pipeline validation gate it, with Uniform fallback. Variable-size packets and higher per-draw limits are not implemented.
- Connected Physics validates intermediate values and restores the driver checkpoint on failed integration. The original bounded timestep and AVS solver remain; not a full upstream solver port.
- `python Tools/build.py ios --stage-apple-cross <new-directory>` (or macos) stages a Flutter Runner, canonical sources, native plugins and Apple permissions. The iOS tracker model is validated and staged by the existing installer when enabled. Requires a local Flutter CLI; no link, sign, IPA or Manager integration. Native Xcode build retains its existing path.
- Actual Flutter/Rust/WGSL/GPU/Apple SDK compilation and device verification remain necessary. Reference tests exercise binary coverage algebra and the staged files using a synthetic Runner, not native runtime.
