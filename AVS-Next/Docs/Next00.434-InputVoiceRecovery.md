# Next00.434 — Input and Voice Recovery
- Exact base: 433, manifest SHA-256 0e6b5a761802239c21d11bb3ac61ad107c929048dbcf97dcf5ac497f678044a3. Supersedes the invalid flat 434 archive; do not use it.
- Read UTF-8 VOICEVOX manifest and ready marker explicitly; use Python -X utf8 in catalog, synthesis and pack jobs. Verified base receipt remains intact. A malformed optional pack is excluded with a stderr diagnostic; base failures still fail closed, requested packs are hash checked before synthesis. No runtime reinstall or hash relaxation.
- Common and nested editor keyboard handlers defer to editable focus and Unicode input; transform modal only handles its own commands. Flutter test covers composing input and shortcut exclusion. Windows native IME remains to be verified.
- Hide PhotoCraft label in dock title/tooltip; no change to IDs, project formats or attribution.
- Host regression: CP932 simulation, fixture catalog/synthesis/receipt tamper checks, interaction reference, shader partition. Actual Flutter/Rust compile, Windows IME and real VOICEVOX inference not executed here.
- Media/GPU, lazy indexing, time stretch, and voice catalog outstanding work remains open. Preserve all 433 media changes.
