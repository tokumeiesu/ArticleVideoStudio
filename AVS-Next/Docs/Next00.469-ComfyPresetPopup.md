# Next00.469 — ComfyUI node dock preset popup

User clarified on 2026-12-12 that the ComfyUI-compatible dock itself is the node editor. Presets are accessed via a button inside that dock, not a separate dock or a permanently displayed preset list.

- The ComfyUI dock's primary content is the existing node canvas, now sized to its available dock viewport (minimum 180 logical pixels; fallback 350 for unbounded constraints). Canvas state is kept alive when scrolling to execution controls/results. Raw API JSON is under a collapsed advanced editor.
- The プリセット button opens a modal with register-current, import API JSON, refresh, select, delete and close. The prior schema-1 ComfyPresets directory and file format are unchanged. No model loading, dependency installation or inference occurs when selecting a preset.
- Selection returns the preset to the originating dock. The dock checks its mounted state, AI instance/generation and job state, restores existing settings and graph, clears stale catalog hints and resets the canvas selection/layout/camera to avoid reusing coordinates for unrelated nodes with the same IDs. Presets do not store node coordinates (existing .avswf layout save/load remains available).
- Cancel leaves the graph unchanged. The native generation and MIDI composition docks remain separate.
- New Python source-contract checks and a Flutter widget test are included. The Flutter/Rust SDK and actual device GUI are not available in this verification environment. The popup interaction test is supplied but not executed here. Model support, DD-FG/ZeroFG and AUDIO execution are unchanged from 00.468.
