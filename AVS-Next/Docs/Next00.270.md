# Next00.270 — TorchCustomTensorResume

基底: Next00.269-NativeTorchCpuEnvironment。共通設定画面を唯一の環境管理入口とする。

## 実装
- Foundation版 `avs_dependencies_e11c.py`・`avs_graph_e11c4c.py` はバイト同一。`discover`、`validate`、`execute_custom`、`ImageTensorE11c4b`、`torch_tensor_probe` を再利用する。既存の純Python・NumPy経路を維持。
- `torch_wheels_plan/acquire/verify`、`torch_import_plan/check`、`torch_custom_plan/execute` を追加。固定CPU torchのバージョンを外部依存として解決し、不適合候補は除外。その他のネイティブwheelは未対応。旧版実行契約が扱う外部依存はtorchのみ。既存torch同梱パッケージの名前衝突は拒否する。
- キャッシュはCPU torchの固定lockを正規JSON化したSHA-256で分離。実行前にnative環境の全ファイルと追加wheelを再照合し、純Python wheelはジョブ専用一時領域にコピーして再検査する。planでは第三者コードをインポートしない。実行は固定lockと明示承認が必要。
- 共通設定に「PyTorch用依存wheel」「PyTorch依存モジュール実行検査」を追加。画像生成ドックの既存PyTorchスイッチとカスタムモジュール欄を接続。CPU float32 BHWC、batch=1、128×128以下、SaveImage 1個の旧版契約を維持。
- `StudioAutoSetupR141ifix6.Fetch` の取得再開方式を再利用。SHA-256別の `.whl.part` を保存、206 Content-Range/Content-Length検査、200なら再開せず上書き、416時に途中ファイルを除去、サイズ上限、最終ハッシュ照合後に原子的に公開。PyTorchのindexがサイズを供給しない場合も上限と最終ハッシュを適用する。途中ファイルの再利用は次の導入操作で行う。自動リトライや全導入のキャンセルUIではない。

## 検証
- `Tests/environment270_reference.py`: 269と同じ実CPU torchの再梱包を用いた専用CPython 3.13.5実行。固定依存閉包、旧版テンソル検査、標準ノード、2つの試験純Python wheelの依存解決、実インポート、実torch.Tensorのカスタムノード、PNG全画素/CRC、未承認・dtype・改変拒否と再取得。新しいカスタム経路を試験。HTTPは模擬。
- `Tests/torch270_resume.py`: 新しい取得再開実装で短い応答、206再開、200リスタート、範囲不一致、ハッシュ不一致、完全な途中ファイルのオフライン再利用を確認。
- `Tests/platform_adapters.py` 6/6、`Tests/flutter_lifecycle_guard.py` 3/3（静的検査）。

## 制約
Linux x64 CPython 3.11〜3.13向けソースのみ（実検査3.13.5）。公式wheelの実取得、Flutter/Dart/Rust全体コンパイル、総合回帰、実機GUI、他OS PyTorch、GPU、KSampler等の拡散グラフは未確認または未対応。第三者コードはアプリと同権限で、セキュリティサンドボックスではない。処理中断時の子プロセス完全管理は未完成。00.269の専用CPython環境はソース照合により再構築を求める。既存wheelキャッシュを保持。
