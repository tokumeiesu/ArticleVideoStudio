# Next 00.648 — Niji Animation Choice

Clip metadata `legacy.puppet_animation648`: absent = previous auto policy (sole named animation), empty = rest, nonempty = exact INP1 animation name. No INP data is modified. Core revision and selection guards, editable hierarchy validation, name lookup on commit; missing or unsupported animations fail visibly rather than falling back. Both the properties dock and model timeline preview write the same command. Composite plan and GPU request carry the choice; per-placement physics session resets when the choice changes. Static transform and channel edits now accept puppet placements.

Native offline export remains unconnected; the editor timeline preview retains its existing source-clock limits, including the lack of lane-loop handling there. 10-second physics seek limit remains. Flutter/Rust toolchain unavailable in this environment; added executable tests for future SDK runs and independent Python checks.
