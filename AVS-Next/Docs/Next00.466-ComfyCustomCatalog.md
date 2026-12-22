# Next00.466 — Comfy Custom Catalog

Desktop ComfyUI dock: enter the installed module name, select pure Python, NumPy or PyTorch, then explicitly approve schema inspection of the verified wheel lock. The existing worker imports the snapshot and calls INPUT_TYPES without instantiating or running nodes. The list displays supported scalar and IMAGE input/output types; select a candidate to append an API node with required defaults or null IMAGE inputs. Boolean values are editable in the node editor. No code is executed on opening the dock. The runtime still requires independent execution approval and validates the graph.

Only existing pure-wheel-compatible contracts are listed; hidden/dynamic/enum input contracts are excluded. Optional inputs are displayed but not inserted automatically. The editor still infers custom sockets; multiple outputs are listed but only inferred/connected ports appear on canvas. No automatic repository scanning, custom native packages, mobile or GPU expansion. Schema inspection may run arbitrary third-party Python, not sandboxed. Bounds: 128 mapping entries, 32 input definitions per node, 8 outputs. Defaults are suggestions, not a semantic guarantee. No new model size restriction.

Host tests use actual verified fixture wheel imports and existing CPU tensor regression scripts. Flutter/Rust compilation and device GUI are not verified.
