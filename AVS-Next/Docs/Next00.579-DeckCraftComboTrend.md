# Next00.579 — DeckCraft Combo Trend
Exact base 00.578. Shared Flutter + Rust only; no new AI chat or timeline.

- 13 additional single-outline AVSV shapes (100 total); same normalized vertices in Dart and Rust. Basic approximate curved silhouettes, not full preset geometry or adjustment parameters. 5 new editable preset exports (38 total); others keep the existing image fallback. Import maps all 13 new names. Existing preset conversion warnings apply.
- Combo: first series column, later series line, shared category and value axes; 1–8 series, one series exports as ordinary column. Native OOXML grouped bar and line series reference the original embedded XLSX. Basic readback only for a single clustered column series followed by standard line series with matching axes and category caches. No dual axis, arbitrary per-series chart type, or general combo fidelity.
- Scatter: optional global linear trend using normalized least-squares coordinates; no raw data change, degenerate constant X or singleton skips the trend. Native linear trendline for all series; import supports simple all-series linear setting, not equation/R²/forecast or per-series trendlines. Existing shared-X limitation remains.
- Common AI edit patch accepts chartType564=combo and trendLinear579 (boolean). Shared undo and deck recipe pipeline unchanged. No native connector read/write changes.
- Tests: Python static wiring and independent reference arithmetic; Dart and Rust regression tests authored, not run because the toolchains are unavailable. No actual Office/GPU/5-OS runtime verification.
