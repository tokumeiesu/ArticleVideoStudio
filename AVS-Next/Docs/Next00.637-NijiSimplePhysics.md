# Next 00.637 — Niji Simple Physics

## Implemented
- INP1 `SimplePhysics` resource creation under ordinary Node, optional target from armed parameter, pendulum and spring-pendulum presets.
- Inspector: target parameter, model type, mapping mode, local transform lock, gravity, length, frequency, both damping ratios and both output scales. Updates use existing document save transaction; unrelated fields and binary texture/extension tail are retained.
- Basic Auto-Physics for one unrigged leaf Part: create signed 1D parameter, three ordinary `transform.r.z` keys (-pi, 0, pi), and linked pendulum in one model edit. The Part keeps its existing pivot; driver starts at that Part's local translation and rest length is estimated from world Y extent. No material recognition or deformation-mesh auto-rigging.
- Isolated Physics Test dialog: synthetic XY anchor drag, one selected driver, bounded RK4 rigid/spring simulation, four legacy parameter mappings, normalized output into PuppetPose606 and the existing textured canvas. Pause/reset/close. Does not write generated pose into the document. The timer is disposed with the dialog.
- Known leaf SimplePhysics nodes without unknown fields no longer unnecessarily block unrelated unrigged mesh topology / wrapper creation. Unknown advanced drivers and extensions remain guarded.

## References and provenance
- User-provided nijigenerate: `source/nijigenerate/panels/inspector/simplephysics.d`, `commands/node/simplephysics.d`, `autorig/deterministic/native.d`, `autorig/deterministic/physics.d`.
- User-provided Inochi2D main: `source/inochi2d/nodes/legacy/simplephysics.d`.
- Inochi2D v0.8.6 source (BSD-2-Clause, Inochi2D Project, author Asahi Lina): https://raw.githubusercontent.com/Inochi2D/inochi2d/v0.8.6/source/inochi2d/core/nodes/drivers/simplephysics.d . Verified legacy numeric `param` UUID, enum values, field names, gravity/length and output equations. Dart implementation independently written; it is not a copy of the upstream D runtime.

## Scope / limitations
- Test only: synthetic unrotated anchor, no real parent motion, driver parameter-binding property offsets, combined driver execution, live tracking, timeline or playback integration, no upstream-exact simulation time integration. Local-only output uses the synthetic anchor coordinate convention. Unsupported interpolation/bindings are reported by the existing preview evaluator. Preview uses the current CPU pose path and may be expensive on complex puppets.
- New drivers use INP1 integer UUID references; INP2/string GUID and actual nijilive import/export roundtrip are not validated. Existing extensions block new resource creation, following conservative edit policy. Invalid/unrecognized settings are preserved instead of normalized implicitly.
- Bounded test settings: length 1–100000, gravity scale 0–100, frequency 0.01–30, damping 0–5, output scale +/-100; effective acceleration <=1e6; dt <=50 ms with adaptive substeps. Not a claim that these are upstream limits.
- Existing limitations on rig reparenting, complex mesh deformation, GPU and physics remain. Auto-Physics preset uses a scalar rotation, not nijigenerate's deterministic material-based auto-rigging.

## Verification
- Tests/niji637_reference.py: 5 independent numeric/source reference checks passed, including 1000 angle/mapping samples, 200 spring equilibrium/damping cases, 2001 rotation-key interpolation samples.
- Relevant niji610/611/612/614/616/618/624/631/632/634/635/636/637 reference suites: 59 total, 57 passed, 2 optional upstream-file checks skipped. Not a Dart runtime test.
- Lexical delimiter checks on four changed Dart libraries and the new test file passed.
- Flutter/test/niji637_test.dart: 4 actual Dart tests added; not executed (Flutter/Dart SDK unavailable). No runtime compilation or device verification.
