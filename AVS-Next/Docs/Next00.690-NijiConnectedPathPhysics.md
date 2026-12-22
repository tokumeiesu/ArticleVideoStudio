# Next00.690 — Niji Connected Path Physics

Fixed cumulative update base: Next00.676. No Manager or platform-specific changes.

- Connected Pendulum and Connected Spring Pendulum for a single direct Dynamic Path, 2–8 nondegenerate control points, at most 32 drivers per session. Additive deformation only; ordinary Node ancestors and direct ordinary Part leaves as in 00.689.
- Port of angular/spring recurrences from the supplied nicxlive `core/nodes/deformer/drivers/phys.cpp`; uses AVS's bounded time steps (0.05 s/frame, 0.01 s/substep), fixed authored control polygon, AVS composed matrix and existing curve transport. Not the complete native filter or state machine. Imported transient native state is not used. Physics-only mode, mixed/nested dynamic paths, and combined complex filters remain unsupported.
- Inspector: existing Dynamic mode, Auto-Physics, Physics Type, Pendulum Gravity scale / Restore force / Damping / Input scale / Propagate scale. Spring uses stored/default settings. Existing common document change/save path. Disable Auto-Physics before turning off Dynamic mode. Settings persist in `physics` and `physicsType`; runtime state is session-local.
- Existing SimplePhysics parameter evaluation precedes the direct Path driver pass; checkpoints include Path state and restore pose without an additional time step. Common preview, timeline and live session use the same solver. GPU curve drawing is reused; physics itself is CPU.
- Independent numerical/source checks and narrow static source checks only; Flutter compiler and Flutter runtime tests unavailable. No real GPU or device claim.
