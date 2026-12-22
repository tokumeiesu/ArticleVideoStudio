# Next00.435 — Generation Agent

Base: exact Next00.434 InputVoiceRecovery. The earlier loose 00.435 source patch is superseded and must not be applied.

- Existing `画像生成AI` placement ID retained, displayed as `生成AI`. Native stable-diffusion.cpp direct image generation stays simple. Separate ComfyUI互換 dock uses the existing internal runtime and graph JSON. Visual editor supports moving cards, typed socket selection, adding/removing supported nodes, numeric/text parameters, and cycle checks. API JSON can still be edited. The actual execution backend retains all admission limits.
- Generated image drop atomically creates asset and placement, default 5 seconds, rejects occupied target (no overwrite). Normal pool-only registration remains available. Source file is cleaned if command fails.
- AI chat video mode translates one validated plan into a trim/split/set_clip_media command. Auto-apply opt-in (default false). Revision, selection, playhead and lock checks. No arbitrary commands, no autonomous multi-step editing yet. Transcript context is reused if already saved.
- Existing Whisper tiny/base execution is retained; save source-time SRT as UTF-8. No subtitle clip generation or longer transcription yet.
- Disposable strip cache: best-effort 1 GiB budget checked at most every 10 min when requested; oldest-modified known files removed. No original media removal. Budget is not a hard real-time cap.
- No full GPU zero-copy, lazy media indexing, arbitrary speed curves, pitch-preserving video audio, desktop AivisHub or OpenUtau catalog extension in this release.

Flutter/Rust SDKs are not available in packaging environment. New Flutter and Rust tests are supplied but not executed. Manager delta materialization and available host regression checks are run separately.
