# Next00.265 — DiffusionEnvironment

基底: Next00.264-iOSBundledPython (exact-base). 共通設定画面を唯一の環境管理入口とする。

## 実装
- Foundation NativeGeneration383 の固定コミット `e92e86fb11b3028ac9edaf63d93709801d106b12`、AvsDiffusionE11.cpp と AvsBackendE11d.h をそのまま移植。AvsMediaE11.cpp は相対 include のみ調整し、依存する旧版3ヘッダーをコピー。画像専用のUnixデスクトップCMakeターゲット。CPUのみ。Gitコミット・submodule状態の照合、既存共通ビルドツール検査、zlibコンパイル・リンク・実行検査と不足時の承認付き導入。導入成功時のみファイルハッシュ記録を確定。
- StudioAutoSetupR141ifix6 / StudioLocalImageR102 のSD 1.5 単一safetensors候補2種、最大5GiB、固定コミット・公開配布元・ライセンス・SHA-256・容量・ヘッダー照合。Whisper由来のHTTPSリダイレクト制約・中断取得再開。2×モデルサイズ+3GiBおよび安全余裕の旧版RAM概算を再利用。Linux cgroup v2のルート制限も考慮、macOSはvm_statの空き・inactiveページ概算。実ピーク保証ではない。
- 設定のランタイム導入とモデル導入を分離。モデル導入時はCPUで256×256・1 stepの生成を検査してから記録保存。画像生成ドックの単一モデル専用プロンプト・ネガティブ・seed・256/384/512・1〜30 step、共通ジョブ・進捗・中断・既存PNGプレビュー・素材登録へ接続。ComfyUIグラフKSampler実行とは別経路。既存グラフ実行は変更なし。
- ワーカーはAVS管理下の短命PythonプロセスでC ABIを呼び出す。外部サーバーなし。ネイティブコンテキストを終了時解放。通常の中断ではstdin EOFとnative cancel、ビルド中は所有プロセスグループを終了。Native model load中などキャンセルに応答しない場合の強制終了あり。全子孫の完全な終了保証なし。

## 実検査と未検査
- `Tests/environment265_reference.py`: 6/6、実CMake/C++で旧版ブリッジ・PNG writerを試験用sd APIにリンク。模擬配布メタデータ・部分取得、導入記録・オフライン再利用・改変拒否、実ネイティブABI呼出・全画素照合、中断、入力制限・RAM概算。初回試験でdlopen中のファイルを直接truncateして終了時SIGBUSが起きたため、改変試験は原子的置換に修正し完走確認。実stable-diffusion.cppや実モデルの推論ではない。
- 実zlibコンパイル/リンク/実行、environment251_reference、environment258_reference、environment264_reference (9/9)、platform_adapters (6/6)、flutter_lifecycle_guard (3/3) 合格。
- 公式ソース・モデルの実取得、本体ビルド、SD実生成、macOSネイティブ実行、OSパッケージ導入、Flutter/Dart/Rustのアプリ全体コンパイル、総合回帰・実機は未実施。Windows・Android・iOS拡散モデルは未接続。macOSサンドボックス等の制約あり。破損runtime/modelの自動修復、GPU/NPU、PyTorch、ComfyUI拡散グラフ、モバイル音声/LLM/Whisperは残課題。
