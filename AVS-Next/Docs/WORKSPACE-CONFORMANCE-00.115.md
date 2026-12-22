# Next 00.115 FlutterRegressionRepair

User Windows 00.114 log: 120 Rust tests passed, 3 ignored, Flutter analysis passed (73 informational diagnostics), Flutter tests 215 passed / 9 failed. No Windows executable yet.

- Real UI fix: replace intrinsic-size AlertDialog in MeshEditor with a bounded Dialog, scrollable body and fixed accessible cancel/confirm actions; keep all controls and viewport. Add narrow-screen widget regression.
- Correct test fixture: pure red instead of Material red swatch; verify alpha and all RGB channels.
- Subdivision test now reaches actual configured vertex/face limits, checks successful steps, atomic rejection.
- glTF fixture now uses JSON-decoded mutable nested containers, enabling three existing invalid/valid cases to execute as intended.
- Preserve actual GLB/glTF normal/ORM support: replace outdated export-rejection expectations with both binary and JSON import/export semantic checks. OBJ normal-map rejection remains. Correct outdated help text.
- Weight paint fixture uses orthogonal view with overlapping front/rear corners and verifies each vertex and coverage sum explicitly.

No tests skipped, no relaxed build policy. No changes to Rust, ABI, Manager, user layout, project schemas or OS-specific adapters. Flutter SDK unavailable in packaging environment: runtime validation of these repairs remains pending.
