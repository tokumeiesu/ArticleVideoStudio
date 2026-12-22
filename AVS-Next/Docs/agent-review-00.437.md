# Next00.437 — Agent Review, Subtitle Edit & Voice Receipts

Base: exact 00.436. All platforms share the same Flutter and Rust contracts.

- AI video plans: stage the existing bounded command list on a detached Core project; return only changed nodes; keep the live project, revision, selection and history unchanged. Retry validation failure at most once via the LLM, never execute raw model commands. Revalidate before applying the accepted plan. This is structural validation, not visual/semantic evaluation.
- Subtitle edit: select a generated subtitle placement and use the edit button in the media analysis dock. Create a new PNG and a new asset reference only for that placement; keep source asset and Undo. The source transcript and sibling placements are untouched. No automatic timing following yet.
- VOICEVOX: recover existing base/pack receipt markers in the catalog without loading model weights; compare recorded file size and modification time (desktop UI at millisecond precision). Display receipt status, not fresh cryptographic verification; runtime SHA and synthesis checks remain authoritative.

Validation: nine existing host scripts (17 unittest cases plus workspace fixtures), three new host reference/source-wiring checks. Rust and Flutter tests added but SDKs unavailable here. No runtime, GPU or actual voice synthesis verified. Native multi-media generation, full GPU zero-copy, delayed indexing, arbitrary speed curves, pitch-preserving time stretching, AivisHub desktop, OpenUtau catalog, non-image generation drag, ComfyUI full compatibility and visual AI review remain open.
