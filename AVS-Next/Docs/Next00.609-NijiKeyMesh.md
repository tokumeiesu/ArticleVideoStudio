# Next00.609 — Niji Key Mesh

Fixed cumulative baseline: Next00.607. Includes all 00.608 changes. No Manager modification.

## Reference
Original attached `nijigenerate-main.zip`: `user-doc/tutorial/ja/02-parameter-definition/03-basic-editing-flow.md`, `source/nijigenerate/panels/parameters.d`, `source/nijigenerate/commands/model/set_deform_binding.d`, `source/nijigenerate/viewport/common/mesheditor/tools/enums.d`, `source/nijigenerate_tests/numeric_serialization.d`. The source requires a single armed parameter and a key location; its deformation binding test uses nested XY pairs. This implementation follows the basic Points / Arm / key location workflow, not the full upstream editor.

## Usage
Select a timeline folder or its model; choose a Part in Resources. Click Points (mesh icon) to edit the base vertices. Use the hand tool for pan/zoom, switch back to Points to move vertices. Click the pencil on a parameter to arm it, select a grid point, then drag a vertex. During drag only the mesh overlay is changed; release commits once to the existing placement transaction. The key menu sets current isolated offsets, resets offsets to zero or unsets the selected key. Return to normal view or test mode to see the combined pose. A second click on the pencil disarms it.

## Data and limits
The INP1 JSON `bindings` / `values` / `isSet` stores per-node `deform` offsets, with XY pairs. Texture/extension section bytes remain unchanged. Existing unrelated keys are not rewritten. Keyed vertex editing is isolated from other parameters; no upstream sparse-key autofill, non-linear interpolation, advanced deformer evaluation, or full texture-based mesh editing is implemented here. Exact grid points no longer need an adjacent defined key for preview. Interpolation still requires defined corners. Only direct Part vertex editing (single vertex) is implemented, not topology insertion, lasso, brush or grid/path tools. Numeric XYZ property binding, INP2, and complete Niji compatibility remain open. No Flutter/Dart/Rust SDK in this environment; actual Dart compile, Flutter tests, and cross-app readback are not verified. Python tests are reference arithmetic, source wiring and container tests only.
