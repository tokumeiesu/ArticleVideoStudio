# Next00.577 — DeckCraft Scatter Outline

- Scatter charts: numeric X values (`scatterX577`), shared across up to eight Y series; defaults to 1..N when unspecified. Explicit X values are validated, preserved on category changes, and editable through the chart pane or the existing AI edit command. The render cache uses numeric XY axes and marker points, including negative and constant values.
- PPTX: native scatterChart with two value axes and numeric workbook cells; read dense numeric caches, preserve common-X series, warn and skip unsupported unequal-X series, reject mixed chart groups. No separate chart model. Office interoperability has not been runtime tested.
- Five new polygon presets in the common AVSV gallery (four directional callouts and reversed manual input), 87 total, four additional editable PPTX presets (33 total). Shapes are approximate single-outline presets, not full DrawingML adjustment geometries.
- Linked straight/arrow connectors use existing raster silhouette for 11 convex presets in addition to existing ellipse/diamond intersections. Other shapes still use rectangular fallback. Orthogonal path routing and obstacle avoidance remain unimplemented; no false completion claim.
- No new AI chat or timeline. All edits reuse the existing project transaction.
- Python source/reference tests and exact-base application checked; Flutter/Rust compilers unavailable. Added 2 Flutter and 2 Rust tests, not run. No GUI, native inference, GPU, or Office runtime verification.
