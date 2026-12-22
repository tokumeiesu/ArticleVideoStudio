# Next00.744 — Niji Mesh Pivot & Numeric Transforms

## 基準・配布

- 正規累積基準: Next00.730 / versionCode 730
- 00.743からの変更を含む累積更新。中間ZIPの個別適用は不要。
- 今回のターゲット: Next00.744 / versionCode 744

## 1. Mesh transform drag correction

The mesh viewport's `localVectorAt(screen, pivot)` helper returns a local-space vector measured from the pivot. The previous drag implementation treated that vector as an absolute local point and subtracted the pivot a second time. This caused incorrect angular and scale calculations when the pivot was not at the origin.

- Rotation now computes incremental signed angle between consecutive pivot-relative pointer vectors.
- Angular steps wrap across +π / -π so a drag crossing the angle seam does not jump almost one full turn.
- Accumulated rotation is applied to the frozen selection base, preventing cumulative vertex drift.
- Scale now uses `current.distance / start.distance` directly; the pivot is not subtracted twice.
- Zero-length and non-finite vectors are rejected before commit.

## 2. Custom pivot

- Rotate and Scale tools expose a Pivot placement control.
- Tap the viewport to set the pivot in model-local coordinates.
- A crosshair marks the pivot in the viewport.
- Reset returns to the current selected-vertex centroid.
- Custom pivot is cleared when the model/part identity or vertex count changes; it remains while switching between Rotate and Scale for the same mesh.

## 3. Numeric transforms

- Rotate supports an explicit angle in degrees.
- Scale supports independent X and Y values, bounded to 0.01–100 by the shared transform validator.
- Numeric transforms use the custom pivot when set, otherwise the selected-vertex centroid.
- The same `onTransform` document commit path is used, so base mesh and armed deformation-key behavior remain unchanged.
- No-op and invalid numeric values are rejected without document writes.

## 4. Verification

- `Tests/niji744_reference.py`: pivot resolution, angular seam, source wiring, per-axis numeric scale and corrected vector contract.
- `Flutter/test/mesh_transform744_test.dart`: custom pivot, angle wrap, scale factor, independent axis scale and invalid inputs.
- `Tests/niji743_reference.py` remains in the suite.

Flutter/Dart analyzer and unit tests were not run because the Dart/Flutter SDK is not available in this build environment. Python source-reference tests are run separately and reported independently.
