# Next00.476 — Auto native dependencies

The existing private desktop CPython/PyTorch node environment now accepts an explicit `[extensions-auto]` section. Example syntax (illustrative package names only):

```text
node-wrapper==1.0
[extensions-auto]
auxiliary-package>=1,<3
```

The first section names the existing small pure zip-importable node package(s). The second section is optional constraints; it can be empty. The solver follows active Requires-Dist requirements from both sections, selects compatible non-yanked wheels, prefers stable compatible versions, checks Requires-Python, and backtracks when versions conflict. The fixed PyTorch bundle is never replaced. Existing `[extensions]` exact pin mode and ordinary pure wheel mode remain supported. The result is the existing pure wheel lock plus, if needed, an ABI-bound `extensions475` lock. All selected packages and hashes go through the existing GUI confirmation; downloads, archive/namespace/metadata checks, cached verification, and explicit execution approval remain unchanged. Planning never imports third-party packages.

Limits: desktop only, 16 pure roots (600 KB per wheel), 64 additional packages (256 MiB per wheel, 1 GiB total compressed, 2 GiB total expanded), 128 metadata calls, 1024 search visits, 24 version candidates per package. Direct URLs, requested extras, source distributions, fixed runtime replacement, auxiliary-to-pure-root dependencies, and wheel installation layouts rejected in 00.475 remain unsupported. This is a bounded resolver, not pip or a complete ComfyUI implementation. The environment is not a sandbox. Metadata planning may succeed before an archive-level check rejects a wheel. No AI model size cap added.

Test: `Tests/comfy_auto_dependencies476.py` exercises incompatible ABI/Python/yanked versions, transitive dependencies, version backtracking, fixed bundle reuse, incompatible requirements, acquisition/verification/tampering, and an actual compiled C extension called by a PyTorch AUDIO workflow after automatic resolution. Index/download responses and product runtime bootstrap are fixtures; no actual PyPI download or music-model inference was performed. Existing related Python regression scripts also pass (hardware-dependent skips remain). Flutter/Rust compilation and device UI not verified. Embedded Python runtime rebuild required.
