# Next00.432 — Timeline Speech Interaction

Exact base: 00.431; Manager 3.60 unchanged. Shared Flutter/Rust implementation; no change to startup shader partition or ABI. Windows shared texture path is attempted automatically and falls back to prior GPU readback after failure. To disable the experimental shared texture on Windows, set AVS_NEXT_WINDOWS_GPU_TEXTURE=0 before launching.

* Selection: revision-checked partial snapshot; project and preview plans are not serialized again. Stable node index, set membership.
* Trimming: both edges, resize cursor, known-duration constant-speed audio/video bounds; no extension beyond source. Variable-rate and unknown duration extension remain unsupported.
* Media strip: early thumbnail, up to 24 source frames, separate serialized waveform queue; width-based 256–4096 min/max bins read every PCM sample, and repaint isolation. A persistent multiresolution peak cache and zero-copy decode are future work.
* IME: focused EditableText and non-ASCII characters bypass workspace shortcuts. Native Windows IME composition has not been tested.
* Removed dock IDs are pruned from existing/imported layouts and hidden from catalog; legacy IDs are still accepted for migration.
* AI editing: chat presentation; retains existing constrained transform proposal and approval, not a new LLM engine.
* Speech: incremental speaker add (existing six-speaker limit), provider filtering, real environment task progress if available, existing installed catalog; no new uninstalled-model catalog. Reorder cards by header drag; secondary click/header menu for removal and per-turn speed/volume; gap in conversation settings. Existing synthesis uses per-turn overrides.

Host reference tests and exact-base verification are separate from SDK compilation. Actual Flutter/Rust tests, Windows GPU performance and Japanese IME must be verified on a real target. Do not treat host reference tests as native runtime proof.
