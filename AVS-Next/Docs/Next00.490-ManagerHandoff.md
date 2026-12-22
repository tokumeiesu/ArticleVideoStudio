# Next00.490 — Manager Handoff

Exact base Next00.489-OfficialManager. Rebuild private desktop CPython because the bundled Python modules changed. No changes to the Manager ZIP format or the existing runtime approval mechanism.

## Operation

1. Prepare the official Manager trial environment and start the official Manager as in 00.489. Each trial uses a new persistent, non-reused data directory under `private-python-v1/manager-sessions490/<session nonce>`; the source/frontend/dependency runtime snapshot is still temporary. Existing normal ComfyUI data is not intentionally shared with the trial.
2. Close the trial, then select `Manager導入候補を取り込む` in the existing ComfyUI dock. The newest session (directory modification time) is inspected by default. Review exact Registry ID/version or HTTPS GitHub repository/commit and the model path, byte count, and SHA-256. Only missing, non-conflicting candidates are included in the approval.
3. After approval, nodes are **reacquired from the canonical Registry/GitHub distribution**, not copied from Manager's mutable checkout. Registry identity is inferred from `.tracking` and `pyproject.toml`; GitHub identity is inferred from origin and detached/branch/packed HEAD, not Git execution. Imported GitHub nodes are pinned to the reviewed SHA. Unsupported, unidentifiable and conflicting nodes are held; same-version cached candidates remain unchanged. The combined dependency resolver is invoked if the official dependency context is ready. Node execution still requires the normal independent approval.
4. `.safetensors` and `.gguf` model files can be copied to the existing model store. The copy streams in chunks, matches the reviewed byte count/hash, and publishes by same-filesystem hard link to prevent clobber. If hard links are unavailable, the import reports an error and removes its partial file. No model byte-size cap was added. The hash identifies copied bytes, not provenance or format validity. Unsupported formats, links, collisions and existing different files are held.

## Boundaries

Not a security sandbox. Official Manager's own pip/uv/git/restart and install scripts may fail or affect the host; this update does not make those flows safe or compatible. No execution or transfer of local modified node code, install scripts, local pip environment, Manager settings, model deletion, or node enable/disable/removal state. The UI targets the latest session; prior session data is retained without automatic cleanup and can consume disk space. The Python operation accepts an explicit session ID. No automatic execution after importing. Official Manager installation/GUI, actual Registry/GitHub requests, Flutter builds, actual model format/inference and all device operation remain unverified. Desktop path only; mobile backend and Windows/Linux WebView remain unconnected.

## Verification

11 new offline Python cases including persistent session identity, metadata, real canonical archive extraction, stale selection/approval, version collisions, link rejection, real multi-chunk model copy, atomic failure cleanup, host dispatcher and combined dependency invocation. 105 existing related Python cases rerun successfully (fixture-backed upstream and wheel acquisition, including 00.489 trial launch). Flutter SDK unavailable. Exact-base archive built and verified with Universal Manager's own next_series/delta_update implementation.
