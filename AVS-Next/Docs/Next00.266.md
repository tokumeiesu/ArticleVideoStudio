# Next00.266 — LlamaAcceleratorSelection

基底: Next00.265-DiffusionEnvironment (exact-base)。共通設定画面を唯一の環境管理入口とする。

## 実装
- `StudioAutoAcceleratorR141ifix14f` の b12708 固定公式Windows x64 CUDA 12.4 ZIP・CUDA DLL ZIP・Vulkan ZIPの3組の名前とSHA-256を再利用。`StudioOfficialLlmR141ifix6.InstallAsync` とNext既存の固定取得・展開・ハッシュ記録・改変検出を利用。System32のCUDA/Vulkanローダー候補検出後に、利用者が設定で承認したときだけ取得。CUDAとVulkanは別領域に導入。ドライバー変更なし。通常生成からの実行コード取得なし。実 `--list-devices` 成功後に正式登録。
- 旧版 `ParseDevices` / `DraftBytes` / `LegacyPeak` / `RunSessionAsync` の処理を再利用。Windows x64の生成開始時に、導入記録と全ファイルを照合し、`--list-devices` で空き専用メモリを再検査。Windows `GlobalMemoryStatusEx` でホスト空きRAMも確認。推定必要量 = 2×モデルバイト + 1GiB + max(0,context-4096)×256KiB。VRAMには旧版512MiBに加えて10%（最低256MiB）と編集余裕256MiB、RAMには10%（最低256MiB）と編集余裕512MiBを追加。実測ピークやOSメモリ確保の保証ではない。
- CUDA→Vulkan→CPUの順に事前選択。GPU時は旧版と同じ `-ngl 99 --device ID`、CPU時は `-ngl 0`。固定16384 context。GPU選択後の起動失敗・生成失敗・中断で自動再生成はしない。既存CPUランタイムは必須。モデル初回検査は従来のCPU経路。モデル常駐・外部サーバー接続なし。LLM生成/モデル検査/公式CPU導入/GPU導入で同一runtimeロックを使用、重複起動を抑制。GPU取得途中のEOFキャンセル確認と公開前確認を追加（ネットワーク読み取り/展開/プローブの即時中断ではない）。他機能を含む総合RAM/VRAM予約は未実装。
- `WindowsNpu` の固定PowerShell/CIM照会を再利用。NPU等候補名を最大5件表示、実行不可。GPUが未導入・未検出でもNPU推論成功を表示しない。共通設定の新規項目はWindows x64のみ有効、その他4OSは未接続と明記。

## 検査
- `Tests/environment266_reference.py` 3/3: 旧版固定3配布情報・GPU一覧解析・メモリ計算、実ZIP配置とDLL併合、ハッシュ照合・オフライン再利用、試験用実プロセスでCUDA→Vulkan（VRAM不足）、改変拒否→Vulkan→CPU、RAM不足、キャンセル済み導入拒否、認証付き推論リクエストとGPU引数、設定と排他の静的検査。Linux上の試験用実行ファイル・GGUF・HTTPサーバーであり、本物のGPU推論ではない。
- `environment252_reference`、`environment258_reference`、`environment265_reference` (6/6)、`platform_adapters` (6/6)、`flutter_lifecycle_guard` (3/3) 合格。
- 公式GPU配布物の実ダウンロード・DLL配置互換性・Windowsドライバー検出/CIM/実VRAM取得・実モデルGPU推論・Dart/Flutter/Rust全体コンパイル・総合回帰・実機は未検査。Linux/macOS/Android/iOSのGPU・NPU経路、Windows/モバイル画像生成、ネイティブwheel/PyTorch、モバイルLLM/Whisper/音声、共通予約/完全中断/修復は残課題。
