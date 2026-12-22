# Next 00.639 — Niji Physics Chain

The model test canvas now uses `PuppetPhysicsSession639`. Every enabled,
unique-target, supported SimplePhysics driver is a candidate. A conservative
edge is added whenever a physics output binds the consumer's anchor or any
ordinary Node ancestor. Dependencies include rejected producers; their
consumers cannot use stale physical output. Stable topological layers allow
independent drivers to share one pose evaluation. Cycles, downstream nodes
of cycles, missing producers, and duplicate targets are reported/blocked.
Runtime upstream failures skip dependent branches and reset their state;
an invalid generated pose discards the frame and resets the session. The
source document and existing bindings are never mutated.

Reference: supplied Inochi2D `source/inochi2d/puppet.d` (update parameters,
update transform tree, update drivers, update transform tree again), and
`nodes/legacy/simplephysics.d` (input/tick/output). The AVS topological
scheduler is an explicit independent policy, not exact upstream driver
ordering. Ordinary Node anchors only, max 32 active candidates, CPU,
existing 33 ms UI timer and bounded integration retained. No live/timeline
integration, cyclic solver, or GPU execution in this release.

Validation: `Tests/niji639_reference.py` independent Python graph and numeric
checks; `Flutter/test/niji639_test.dart` Dart integration tests (not executed
without SDK). Manager cumulative exact-base 607 package verification.
