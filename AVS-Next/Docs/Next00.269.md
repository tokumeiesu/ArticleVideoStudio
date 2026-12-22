# Next00.269 — NativeTorchCpuEnvironment

00.268 exact-base. 設定 → 環境の導入・検証にCPU PyTorchを追加。独立ドックなし。既存のDAW/NumPy/純Python環境を変更しない。

## 実装
- Foundation05.39 の `avs_dependencies_e11c.py` の `torch_tensor_probe`, `validate`, `ImageTensorE11c4b` と `avs_graph_e11c4c.py` をバイト同一で再利用。旧版はtorch候補検出と実演算契約を持つが、実PyTorchの自動導入は未実装だったため新規接続。
- 今回の固定構成は開発環境にある実CPU PyTorch 2.10.0+cpu と9依存ライブラリのバージョンを採用した。旧版からの固定版指定ではない。Linux x64 CPython 3.11/3.12/3.13のみ。公式CPU wheel indexのSHA256付きリンクとPyPIの固定release metadataを照合、ABIタグと配布ホストを制限。正式導入前に利用者がファイル名・SHA256を承認。
- `native_torch.py`: 大きなwheelをメモリに一括ロードせず、上限付きストリーム取得、SHA256照合。ソース配布物・pip・任意コマンドを実行しない。キャッシュのハッシュ照合、専用ステージへ展開、依存メタデータの旧版PEP508 closure検査、実PyTorchテンソル検査、全ファイルの記録・成功後登録。失敗は以前の登録環境を保持。setuptoolsの既知のWindows用ランチャーとdistutils-precedence.pth、wheelスクリプトは実行せず展開から除外。取得済み登録環境はオフラインで再検査し再利用する。全体の導入中断再開・子プロセス管理は未完成（今回のストリーム取得は途中から再開しない）。
- `native_numpy.tensor_graph` の既存限定グラフを `ImageTensorE11c4b` のtorch経路に共通化。CPU float32 BHWC batch=1、128x128以下、EmptyImage/ImageInvert/SaveImage、SaveImage一つ。PyTorchカスタムノード・KSampler・GPU・拡散推論は未対応。画像プレビュー・素材登録は既存のAI制作経路を使用。
- `PrivateWorkflowJob` の導入時だけ最大30分。ジョブプロセス終了でテンソルランタイム解放。共通導入ロック下で実行し、システムPythonを変更しない。第三者ネイティブコードはアプリ権限で実行するため完全なサンドボックスではない。
- ソース検証が変わるため、旧専用CPython環境は設定から再構築が必要。既存キャッシュは保持。

## 検証
`verification-00.269.log` 参照。実CPython3.13.5のCホスト、実PyTorch2.10.0+cpuと9依存パッケージのローカル再梱包。HTTPS/indexは試験用。初回試験ではsetuptools内のWindows用ランチャーが拒否されたため、既知の未使用ランチャーだけを展開対象外にし再試験。公式wheelそのものの入手/展開、CPython3.11/3.12、Flutter/Dart/Rust全体コンパイル、総合回帰、実機GUIは未確認。Windows/macOS/Android/iOSのPyTorch、GPU、モデル推論、モバイル音声・cpp実行、Windows Appleクロスビルドは未完成。
