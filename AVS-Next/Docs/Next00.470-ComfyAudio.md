# Next00.470 — Comfy Audio
- ComfyUI互換ドック内の既存ノードキャンバス＋プリセットボタンを維持。SaveAudio を追加し、承認済み PyTorch カスタムノードの AUDIO 型（waveform, sample_rate）を型付き端子で接続する。
- CPU float32 [1,C,T]、C=1/2、8–48 kHz、最大15秒、単一出力、32ノード以下、全ノードが出力に到達するグラフに限定。NaN/Inf、異常な形状、非対応デバイス、未承認・改変wheelを拒否。PCM16へ量子化する際は [-1,1] にクリップ。既存5 MiB IPCを維持するための出力制限であり、AIモデル容量の制限ではない。
- 生成結果のRIFFヘッダー、サンプル数・型・出力IDを検査してから公開する。試聴停止・WAV保存・通常素材プール登録・タイムラインD&D。Rust Coreは通常のWAV再生経路、リビジョン検査、重複拒否、単一Undoを使用。
- 旧IMAGE実行、ネイティブC++生成ドック、AI作曲・編曲ドック、プリセット保存方式を維持する。
- `Tests/comfy_audio470.py`: ホスト実PyTorch、検証済み試験用wheel、実波形の利得処理・PCM比較・境界拒否・依存ロック。固定版私有PyTorchの導入は模擬化。Flutter・Rust SDK用テスト同梱、実コンパイル・実機試聴は未検証。
- ACE-Step 1.5、MiniMax-Music3、YuE2、HeartMuLa、Stable Audioの実モデル・完全ComfyUI環境・LATENT/MODEL型は未接続。GPU AUDIO、Android/iOS、長尺ファイルIPC、DD-FG/ZeroFGは未完成。第三者コード実行はサンドボックスではない。
