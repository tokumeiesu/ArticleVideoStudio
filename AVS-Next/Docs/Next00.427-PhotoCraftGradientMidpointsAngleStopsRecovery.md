# Next00.427 — PhotoCraft Gradient Midpoints & Angle Stops Recovery

The handoff contains 425, not 426. Log shows 426 delta rejected because its base manifest hash differs. This recovery delta is built directly from verified installed 425 to 427; it is not a 426-base update. No bypass or manifest edit on the user's installation. Apply Manager 3.58 first, restart Manager, then the Next delta using ZIP auto-detection.

- Independent color/opacity outgoing segment midpoints (1–99%, default 50%), dock slider/reset, legacy two-value stops, optional third value, Rust and Dart validation and serialization. Gradient map's color-only editor remains unchanged. Existing blend/rasterization uses the same ramp fraction. New stop insertion samples the existing ramp; non-default midpoint shapes may change on insertion/removal.
- Angle stops on transformed inner/outer circular tracks, separate endpoint markers, hit testing in source coordinates, clockwise movement including seam crossing, reverse, sampled insertion, existing edit/delete/commit path. Small or strongly scaled rings can have close markers; touch behavior needs device verification.
- Prior chisel conditional literals remain corrected. Existing full builder shader check retained; Manager 3.58 fixes desktop launch staging.
- Added Flutter and Rust tests (not executed here); Python reference models and static source tests are not native runtime tests. No Flutter/Dart/Rust toolchains in this container. Windows launch and other OS builds/device tests remain unverified.
