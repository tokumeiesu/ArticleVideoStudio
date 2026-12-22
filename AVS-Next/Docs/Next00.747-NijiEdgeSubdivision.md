# Next00.747 — Niji Edge Subdivision & Attribute Interpolation

## 基準・配布

- 正規累積基準: Next00.730 / versionCode 730
- 00.746までの変更をすべて含む累積更新。
- 今回のターゲット: Next00.747 / versionCode 747

## 1. Selected edge subdivision

- Niji Points/Lasso topology toolbarに「選択した辺を中点で分割」を追加。
- 2頂点を選択し、その組み合わせが既存三角形の辺である場合のみ実行。
- 選択辺の中点に新しい頂点を追加し、隣接三角形を2つに分割。
- 元三角形の循環順序から新しい三角形を生成し、面の向きと頂点順序を保持。
- 境界辺は1面、通常の内部辺は最大2面を分割。3面以上が接続する非多様体辺は拒否。
- 追加頂点を保存成功後に選択。

## 2. UV and vertex attribute handling

- UVは両端の算術中点を追加し、既存UVは変更しない。
- normals / colors / tangents / weights / bone_weights / bone_indices / vertex_colors / vertex_coloursの既知配列は、検証済みstrideで中点属性を追加。
- Bone Indexは両端で同一であることを要求。異なるBone Influence構成は拒否。
- 不明な頂点インデックス配列、vendor extension、変形キー結合、Weld/Depth Rigged Part、無効Index、既存縮退面、非多様体辺、容量超過は推測せず拒否。
- 既存のdocument encode/parseとsave/undo経路を使用。

## 3. Tests

- `Tests/niji747_reference.py`: 境界辺・内部辺の分割、三角形向き、UV中点、頂点属性補間、Bone Index一致、非多様体・非辺・未知属性拒否。
- `Flutter/test/mesh_topology747_test.dart`: document-level edge split、UV/attribute補間、Bone Influence保護、無効・非多様体入力。
- `Tests/package_checks.py`に00.747参照試験を追加。

## 4. Verification limits

- Niji 694/695/729〜747のPython参照試験を実行し成功。
- `Tests/platform_adapters.py` 6/6成功。
- Flutter/Dart analyzer・widget tests、Rust compile、WGSL validation、実機GUI/GPUはSDK/実機がなく未検証。
