# Next00.520 — Mobile Manager Git

Base: Next00.519-MobileManagerDeferred. Android normal build remains Windows/PowerShell.

## Changes
- Isolated Manager session subprocess compatibility reads real `.git/HEAD`, loose and packed branch refs, and the HTTPS GitHub origin from local repository metadata. Supports `-C`, `rev-parse HEAD`, `rev-parse --verify HEAD`, `branch --show-current`, `symbolic-ref --short HEAD`, `remote get-url origin`, `config --get remote.origin.url`. SHA-1 refs only; this is not full Git object validation or GitPython.
- A supported public HTTPS `git clone` command to a new direct child of the private `data/custom_nodes` folder records an atomic, deduplicated request. Returns failure, explicitly stating clone was not performed. No checkout, no fake `.git`, no external Git, no code execution. Unsupported arguments/transports, symlinks, existing destinations are refused.
- Existing stopped/verified Manager handoff UI lists deferred Git requests alongside local installed nodes. Resolve public repo/default branch, pin SHA for review, recheck on approval, use existing verified GitHub archive staging. If the default moves between review and approval, reject the stale selection. Existing same-version candidates are reused; conflicting candidates are not overwritten. Deferred clone does not preserve an arbitrary target folder or Git history; it only obtains the canonical node candidate.
- `manager_git518` remains false: no full Git executable/GitPython compatibility, version emulation, live checkout, fetch/pull, private repo, branch switching, or Git object validation. A Manager requiring those at startup may still fail before a verified session exists; such requests are not recovered here. No iOS backend changes. No model capacity limits changed.

## Tests
`Tests/comfy_manager_git520.py`: host Git fixture comparison (including packed refs), deferred clone rejection and request storage, path/link refusal, actual fixture archive staging via combined mobile Registry bridge, approval/default branch changes, deduplication and offline reporting. Existing related Python tests rerun. No Flutter, APK, IPA or actual online GitHub/Manager validation in this environment.
