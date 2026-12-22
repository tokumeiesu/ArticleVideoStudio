# Next 00.610 — Niji Mesh Tools
Fixed cumulative base 00.607. Upstream: nijigenerate Points (`point.d`), Lasso (`lasso.d`), Resources (`widgets/output.d`) and NodeMoveAction (`actions/node.d`).

- Points selection, Shift add, Ctrl remove, Shift+Ctrl toggle, explicit additive touch mode, select all/clear. Regular lasso and group movement. One transaction per drag, including armed deform keys. Cancel discards preview.
- Conservative topology creation inside a triangle with interpolated UV and deletion of selected vertices and incident faces. Existing bindings, unknown mesh attributes and advanced nodes/extensions block topology changes. No automatic hole fill, arbitrary edge connection, grid/path deformer or poly-lasso yet.
- Resources single-node long press drag to reorder before rows or reparent into rows. Basic static 2D TRS and relative z preserved; cycle, singular or shear transforms rejected. Complex rig reparent disabled; same-parent reorder permitted. Root selected after change to avoid index drift.
- Existing INP1 payload/UUID and folder binding are retained. INP2 and full nijilive rendering compatibility remain incomplete. Dart/Flutter runtime validation is not performed in this environment.
