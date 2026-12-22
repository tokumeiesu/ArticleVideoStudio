# Next00.734 — DepthBone GPU Resource Reuse & Niji Batch Transform

## 基準・配布

- 正規累積更新基準: Next00.730 / versionCode 730
- 00.733を含む00.730からの全変更を保持するexact-base cumulative delta。
- 今回のターゲット: Next00.734 / versionCode 734
- Flutter/Rust SDK、WGSL validator、実機GPUがないため、Dart/Rust実コンパイル、GPU dispatch、実機描画は未実施。

## 1. DepthBone GPU authoring resource reuse

`gpu_skin672.rs` のauthoring-only compute backendを再構成。

- Rendererセッションごとに`DepthSkinner672`を遅延生成し、WGSL shader moduleとcompute pipelineを保持。
- points / sources / output / readback bufferを容量拡張式で再利用。必要時のみ次の2の累乗へ拡張し、縮小・再確保を繰り返さない。
- deviceの`max_storage_buffer_binding_size`と`max_buffer_size`を確認してから確保。
- Params uniformも再利用し、`queue.write_buffer`で入力を更新。
- 結果は従来どおりXY displacementだけをreadback。canonical double-precision CPU resultとの許容差比較・CPU fallback・保存キー形式は変更しない。
- `release()`はRendererとともにDepthSkinnerのpipeline/buffersを破棄する。
- これはキー作成時のauthoring GPU処理のリソース再利用であり、DepthBoneの通常再生時runtime skinning、CPU姿勢演算の完全GPU化、物理ソルバーGPU化ではない。GPU性能向上率も未測定。

## 2. Niji Nodes multi-selection Inspector

既存の共通Nodes / Inspectorドックへ複数ノード変形を追加。

- 選択ノードに対してX移動、Y移動、Z回転、Xスケール、Yスケールを個別の絶対値として一括設定。
- 変更しない軸は各ノード固有の値を保持。既存Z移動・XY回転や未知のtransform metadataも保持。
- 変形リセットはtrans / rot / scaleのみを標準値に戻し、未知属性を削除しない。
- 選択ノードまたは祖先に`lockToRoot` / `pinToMesh`がある場合は一括変形全体を拒否。
- 既存の一回のdocument edit / save transactionを利用し、選択・UUID・texture・parameter binding・vendor extensionを変更しない。
- UIの値は主選択ノードを表示。編集した軸のみ選択ノード全体へ適用する。保存後も同一モデル内でUUIDを使って選択集合を再基底化し、複数選択を維持する。別モデルへの切替、primary UUIDの変更、選択UUIDの欠落時は安全に単一選択へ戻す。

## 3. OS capability boundary cleanup

- Removed direct `Platform.is*` checks from the common Niji runtime, DAW instrument editor, MIDI expression UI, SoundFont staging, model-library path comparison, Windows shell picker routing, and tracker setup UI.
- Added adapter-owned capability values for mobile lifecycle, Niji tracker ABI/library/platform/permission requirements, Linux tracker prerequisites, Windows shell picker availability, case-insensitive path comparison, and desktop SoundFont source-path copy.
- Windows / Linux / Android / macOS / iOS adapter staging tests assert these values and that the common GUI has no direct `Platform.is*` branch. OS-specific capture implementations remain under `Flutter/lib/platform/` and are intentionally excluded from the common GUI scan.
- This refactor changes capability routing only; it does not claim tracker SDK availability or native camera inference on every OS.

## 4. Regression

- `Tests/niji734_reference.py`: buffer capacity 5,000 cases、multi-node transform 1,500 randomized documents、stable UUID selection rebase 1,000 cases、axis-only preservation、opaque transform metadata、source wiring。
- `Tests/platform_adapters.py`: 5OS adapter capability staging、common GUI no-`Platform.is*`、Android ABI guard、isolated build routing。6 tests PASS.
- `Flutter/test/niji732_test.dart`: transform batch / reset / invalid values / per-axis preservation test added. Flutter SDK unavailable; not executed.
- `Tests/niji732_reference.py`の古い161項上限のsource assertionを、00.733の実装上限6,000項に修正。
- `Tests/package_checks.py`から00.734 referenceを呼び出す。

実行済み: niji672、681/682/683のarchive-independent tests、694/695、729/730/731/732/733/734 reference suites。上流`nijigenerate-main.zip`が作業領域にないため、681/682/683/673のarchive-dependent upstream fixture checksは未実行。`Tests/package_checks.py`は300秒でタイムアウトし、Dart source gate等の多くのチェックは通過したが、全体完了とは判定しない。

## 5. 継続課題

- DepthBoneの通常再生時runtime GPU skinning / no-readback path
- CPU姿勢演算の完全GPU化とCPU/GPU parity
- Connected Physics solver GPU化
- Path/Grid/DepthBoneの可変長GPU deformation storage拡張
- INP2 BC7 texture preview decode
- NijiLive準拠メッシュ/パラメータ編集・複数ノード変形・右クリック操作の追加移植
- Mobile NPU delegate、Apple cross-build Manager統合と実機検証
